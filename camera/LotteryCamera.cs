// Windows desktop camera bridge. The pipe is private to the calling Godot process.
// No audio, files, network endpoints or clipboard are used for live capture.
using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.WindowsRuntime;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using Windows.Devices.Enumeration;
using Windows.Graphics.Imaging;
using Windows.Media.Capture;
using Windows.Media.Capture.Frames;
using Windows.Media.MediaProperties;
using ZXing;
using ZXing.Common;

internal static class LotteryCamera
{
    static readonly Stream Output = Console.OpenStandardOutput();
    static readonly Regex Ticket = new Regex(@"\ALS1:[A-Z0-9][A-Z0-9_-]{2,47}:[0-9A-F]{64}\z");
    static readonly BarcodeReader Decoder = new BarcodeReader {
        AutoRotate = true,
        Options = new DecodingOptions {
            TryHarder = true, PossibleFormats = new [] { BarcodeFormat.QR_CODE }
        }
    };

    static void Send(string line)
    {
        byte[] bytes = Encoding.ASCII.GetBytes(line + "\n");
        Output.Write(bytes, 0, bytes.Length);
        Output.Flush();
    }

    // Never pass a device path through the command line, or trust a changing device index.
    static string Key(MediaFrameSourceGroup group)
    {
        using (var hash = SHA256.Create())
            return BitConverter.ToString(hash.ComputeHash(Encoding.UTF8.GetBytes(group.Id))).Replace("-", "");
    }

    static bool ColorVideo(MediaFrameSourceInfo info)
    {
        return info.SourceKind == MediaFrameSourceKind.Color &&
            (info.MediaStreamType == MediaStreamType.VideoPreview ||
             info.MediaStreamType == MediaStreamType.VideoRecord);
    }

    static async Task<MediaFrameSourceGroup[]> Groups()
    {
        var all = await MediaFrameSourceGroup.FindAllAsync();
        return all.Where(g => g.SourceInfos.Any(ColorVideo)).ToArray();
    }

    static Bitmap ReadFrame(SoftwareBitmap image)
    {
        int w = image.PixelWidth, h = image.PixelHeight;
        if (w <= 0 || h <= 0 || (long)w * h > 16777216 || image.BitmapPixelFormat != BitmapPixelFormat.Bgra8)
            throw new InvalidDataException();
        var pixels = new byte[checked(w * h * 4)];
        image.CopyToBuffer(pixels.AsBuffer());
        var bitmap = new Bitmap(w, h, PixelFormat.Format32bppRgb);
        var locked = bitmap.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, bitmap.PixelFormat);
        try { Marshal.Copy(pixels, 0, locked.Scan0, pixels.Length); }
        finally { bitmap.UnlockBits(locked); }
        return bitmap;
    }

    // Exercise the same BGRA8 buffer conversion in offline tests as in live capture.
    static bool TestImage(string path)
    {
        using (var input = new Bitmap(path))
        using (var copy = Resize(input, 4096))
        {
            var rect = new Rectangle(0, 0, copy.Width, copy.Height);
            var pixels = new byte[copy.Width * copy.Height * 4];
            var locked = copy.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
            try { Marshal.Copy(locked.Scan0, pixels, 0, pixels.Length); }
            finally { copy.UnlockBits(locked); }
            using (var software = SoftwareBitmap.CreateCopyFromBuffer(pixels.AsBuffer(), BitmapPixelFormat.Bgra8,
                         copy.Width, copy.Height, BitmapAlphaMode.Ignore))
            using (var sample = ReadFrame(software)) return Decode(sample);
        }
    }

    static Bitmap Resize(Bitmap input, int limit)
    {
        double scale = Math.Min(1.0, (double)limit / Math.Max(input.Width, input.Height));
        var small = new Bitmap(Math.Max(1, (int)(input.Width * scale)), Math.Max(1, (int)(input.Height * scale)));
        using (var g = Graphics.FromImage(small))
            g.DrawImage(input, 0, 0, small.Width, small.Height);
        return small;
    }

    static bool Decode(Bitmap input)
    {
        using (var preview = Resize(input, 400))
        using (var jpeg = new MemoryStream())
        {
            preview.Save(jpeg, ImageFormat.Jpeg);
            Send("FRAME " + Convert.ToBase64String(jpeg.ToArray()));
        }
        Result result;
        if (Math.Max(input.Width, input.Height) > 1440)
        {
            using (var reduced = Resize(input, 1440)) result = Decoder.Decode(reduced);
        }
        else result = Decoder.Decode(input);
        if (result == null) return false;
        if (!Ticket.IsMatch(result.Text)) { Send("BAD"); return false; }
        Send("QR " + result.Text);
        return true;
    }

    static async Task Scan(string key)
    {
        var group = (await Groups()).FirstOrDefault(g => Key(g) == key);
        if (group == null) { Send("ERROR MISSING"); return; }
        using (var capture = new MediaCapture())
        {
            int failed = 0;

            capture.Failed += (sender, args) => Interlocked.Exchange(ref failed, 1);
            // Called from an STA with a message pump to support the Windows consent dialog.
            await capture.InitializeAsync(new MediaCaptureInitializationSettings {
                SourceGroup = group, StreamingCaptureMode = StreamingCaptureMode.Video,
                SharingMode = MediaCaptureSharingMode.SharedReadOnly,
                MemoryPreference = MediaCaptureMemoryPreference.Cpu
            });
            var source = capture.FrameSources.Values.Where(s => ColorVideo(s.Info))
                .OrderByDescending(s => s.Info.MediaStreamType == MediaStreamType.VideoPreview).FirstOrDefault();
            if (source == null) { Send("ERROR FORMAT"); return; }
            using (var reader = await capture.CreateFrameReaderAsync(source, MediaEncodingSubtypes.Bgra8))
            {
                reader.AcquisitionMode = MediaFrameReaderAcquisitionMode.Realtime;
                int ready = 0;
                reader.FrameArrived += (sender, args) => Interlocked.Exchange(ref ready, 1);
                var status = await reader.StartAsync();
                if (status != MediaFrameReaderStartStatus.Success)
                {
                    Send(status == MediaFrameReaderStartStatus.DeviceNotAvailable ? "ERROR BUSY" : "ERROR FORMAT");
                    return;
                }
                var timer = Stopwatch.StartNew();
                long lastFrame = 0;
                while (timer.ElapsedMilliseconds < 60000)
                {
                    if (Volatile.Read(ref failed) != 0 || timer.ElapsedMilliseconds - lastFrame > 7000)
                    { Send("ERROR LOST"); return; }
                    if (Interlocked.Exchange(ref ready, 0) == 0) { await Task.Delay(30); continue; }
                    using (var frame = reader.TryAcquireLatestFrame())
                    {
                        if (frame == null || frame.VideoMediaFrame == null) continue;
                        using (var data = frame.VideoMediaFrame.SoftwareBitmap)
                        {
                            if (data == null) continue;
                            lastFrame = timer.ElapsedMilliseconds;
                            using (var image = ReadFrame(data))
                                if (Decode(image)) return;
                        }
                    }
                    await Task.Delay(100);
                }
                Send("ERROR TIMEOUT");
            }
        }
    }

    static void Fail(Exception err)
    {
        uint code = unchecked((uint)err.HResult);
        if (err is UnauthorizedAccessException || code == 0x80070005)
        {
            bool system = false;
            try
            {
                system = DeviceAccessInformation.CreateFromDeviceClass(DeviceClass.VideoCapture).CurrentStatus
                    == DeviceAccessStatus.DeniedBySystem;
            }
            catch (Exception) { /* Access status may itself be restricted. */ }
            Send(system ? "ERROR SYSTEM" : "ERROR DENIED");
        }
        else Send(code == 0xC00D3704 || code == 0x80070020 ? "ERROR BUSY" :
                  code == 0xC00DABE0 ? "ERROR MISSING" : "ERROR FAILED");
    }

    // One source pixel per module, including the four-module quiet zone.
    // No camera access, URL requests, or image files.
    static void FormQr(string argument)
    {
        var url = Encoding.UTF8.GetString(Convert.FromBase64String(argument));
        Uri target;
        if (!Uri.TryCreate(url, UriKind.Absolute, out target) || target.Scheme != Uri.UriSchemeHttps)
        { Send("ERROR URL"); return; }
        var options = new ZXing.QrCode.QrCodeEncodingOptions {
            CharacterSet = "UTF-8", Margin = 4,
            ErrorCorrection = ZXing.QrCode.Internal.ErrorCorrectionLevel.M
        };
        var matrix = new ZXing.QrCode.QRCodeWriter().encode(url, BarcodeFormat.QR_CODE, 0, 0, options.Hints);
        using (var bitmap = new Bitmap(matrix.Width, matrix.Height))
        using (var png = new MemoryStream())
        {
            for (int y = 0; y < matrix.Height; y++)
                for (int x = 0; x < matrix.Width; x++)
                    bitmap.SetPixel(x, y, matrix[x, y] ? Color.Black : Color.White);
            bitmap.Save(png, ImageFormat.Png);
            Send("PNG " + Convert.ToBase64String(png.ToArray()));
        }
    }

    // Return converted bytes only for legacy survey exports. Never print raw records.
    static void ReadCsv(string path)
    {
        using (var file = File.OpenRead(path))
        {
            if (file.Length <= 0 || file.Length > 32000000) { Send("ERROR SIZE"); return; }
            byte[] bytes = new BinaryReader(file).ReadBytes((int)file.Length);
            var utf8 = new UTF8Encoding(false, true);
            try { utf8.GetCharCount(bytes); Send("UTF8"); }
            catch (DecoderFallbackException)
            {
                var gb = Encoding.GetEncoding(54936, EncoderFallback.ExceptionFallback, DecoderFallback.ExceptionFallback);
                string decoded = gb.GetString(bytes);
                Send("GB " + Convert.ToBase64String(utf8.GetBytes(decoded)));
            }
        }
    }

    [STAThread]
    static void Main(string[] args)
    {
        try
        {
            if (args.Length == 2 && args[0] == "--csv")
            {
                try { ReadCsv(args[1]); }
                catch (Exception) { Send("ERROR CSV"); }
                return;
            }
            if (args.Length == 2 && args[0] == "--form-qr")
            {
                try { FormQr(args[1]); }
                catch (WriterException) { Send("ERROR LENGTH"); }
                return;
            }
            // Offline test harness. This mode never enumerates or opens a camera.
            if (args.Length == 2 && args[0] == "--image")
            {
                if (!TestImage(args[1])) Send("END");
                return;
            }
            if (args.Length == 1 && args[0] == "--list")
            {
                foreach (var group in Task.Run(async () => await Groups()).GetAwaiter().GetResult())
                    Send("DEVICE " + Key(group) + " " + Convert.ToBase64String(Encoding.UTF8.GetBytes(group.DisplayName)));
                Send("END");
                return;
            }
            if (args.Length != 2 || args[0] != "--scan" || !Regex.IsMatch(args[1], @"\A[0-9A-F]{64}\z"))
            { Send("ERROR ARG"); return; }

            // Stop even if a driver hangs or the host disappears while a frame is written.
            using (var guard = new System.Threading.Timer(_ => Environment.Exit(1), null, 75000, Timeout.Infinite))
            {
                SynchronizationContext.SetSynchronizationContext(new WindowsFormsSynchronizationContext());
                EventHandler start = null;
                start = async (sender, e) => {
                    Application.Idle -= start;
                    try { await Scan(args[1]); }
                    catch (IOException) { } // The workbench has closed its pipe.
                    catch (Exception err) { Fail(err); }
                    finally { Application.ExitThread(); }
                };
                Application.Idle += start;
                Application.Run();
            }
        }
        catch (IOException) { } // Parent has closed the anonymous pipe.
        catch (Exception err) { Fail(err); }
    }
}
