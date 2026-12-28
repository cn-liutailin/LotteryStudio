const Registration=(()=>{
  function isFeishu(event){
    const u=new URL(event.form_url);
    return u.protocol==="https:"&&!u.username&&!u.password&&!u.port&&
      /^(?:[a-z0-9-]+\.)*feishu\.cn$/.test(u.hostname)&&
      /^\/share\/base\/form\/[a-zA-Z0-9_-]+\/?$/.test(u.pathname);
  }
  function link(event,credential){
    const u=new URL(event.form_url);
    if(!isFeishu(event))return u.href;
    const question=event.feishu_field?.trim()||"抽奖凭证";
    u.searchParams.set("prefill_"+question,credential);
    return u.href;
  }
  return {isFeishu,link};
})();
if(typeof module!=="undefined")module.exports=Registration;
