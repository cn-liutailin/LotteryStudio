// The survey never receives the credential via URL or postMessage.
const Registration=(()=>{
  const byId=id=>document.getElementById(id);
  const dialog=byId("survey"), host=byId("surveyHost"), note=byId("surveyNote");
  let frame, timer;
  function reset(){
    clearTimeout(timer);
    if(dialog.open)dialog.close();
    host.replaceChildren();
    frame=null;
    byId("surveyLink").removeAttribute("href");
    byId("surveyText").value="";
    byId("surveyText").hidden=true;
    note.textContent="";
  }
  function show(event,credential,allowed){
    if(!event.wjx_activity||!dialog.showModal)return false;
    const external=byId("surveyLink");
    external.href=event.form_url;
    external.onclick=allowed;
    byId("surveyCopy").onclick=async()=>{
      const original=frame;
      try{
        await navigator.clipboard.writeText(credential);
        if(original===frame){
          byId("surveyText").hidden=true;
          note.textContent="已复制，请在问卷中粘贴并提交。";
        }
      }catch{
        if(original!==frame)return;
        const field=byId("surveyText");
        field.value=credential;
        field.hidden=false;
        field.focus();field.select();
        note.textContent="请长按全选并复制凭证。";
      }
    };
    if(!dialog.open)dialog.showModal();
    if(frame)return true;
    note.textContent="请粘贴凭证，以问卷星的提交成功提示为准。";
    frame=document.createElement("iframe");
    frame.title="问卷星报名表";
    frame.sandbox="allow-forms allow-scripts allow-popups allow-popups-to-escape-sandbox";
    frame.referrerPolicy="no-referrer";
    // Rebuild the known handler inside an opaque origin. Never run pasted markup.
    const code=encodeURIComponent(event.wjx_activity);
    frame.srcdoc='<!doctype html><meta name="referrer" content="no-referrer"><style>body,html{margin:0;height:100%}iframe{display:block;width:100%!important;height:100%!important;border:none}</style>'+
      '<script src="https://tp.wjx.com/handler/jqemed.ashx?activity='+code+'&amp;width=750&amp;source=iframe"><\/script>';
    host.append(frame);
    timer=setTimeout(()=>{note.textContent="若空白或无法提交，请在新窗口打开。提交结果以问卷星为准。"},9000);
    return true;
  }
  byId("surveyClose").onclick=()=>dialog.close();
  return {show,reset};
})();
