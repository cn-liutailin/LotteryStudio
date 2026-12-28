extends RefCounted
# ZIPReader allocates the whole entry on read. Check central directory first.
static func bounded(f:FileAccess,max_entries:=4096) -> bool:
	f.seek(0)
	var b := f.get_buffer(f.get_length())
	var end := b.size()-22
	while end >= maxi(0,b.size()-65557):
		if b.decode_u32(end)==0x06054b50 and end+22+b.decode_u16(end+20)==b.size():
			break
		end-=1
	if end<0 or end< b.size()-65557:
		return false
	var offset:=b.decode_u32(end+16)
	var total:=0
	var count:=b.decode_u16(end+10)
	if count>max_entries or offset+b.decode_u32(end+12)!=end:
		return false
	for i in count:
		if offset+46>end or b.decode_u32(offset)!=0x02014b50 or b.decode_u16(offset+8)&1:
			return false
		total+=b.decode_u32(offset+24)
		if total>96000000:
			return false
		offset+=46+b.decode_u16(offset+28)+b.decode_u16(offset+30)+b.decode_u16(offset+32)
	return offset==end

