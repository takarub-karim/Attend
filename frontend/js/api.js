window.API = (function(){
  function getToken(){ return localStorage.getItem(APP_CONFIG.STORAGE_TOKEN_KEY) || ""; }
  async function request(path, options = {}){
    const url = APP_CONFIG.API_BASE + path;
    const headers = new Headers(options.headers || {});
    headers.set("Accept","application/json");
    const token = getToken();
    if(token) headers.set("Authorization","Bearer " + token);
    if(options.body && !(options.body instanceof FormData)){
      headers.set("Content-Type","application/json; charset=utf-8");
    }
    const res = await fetch(url, { ...options, headers });
    const text = await res.text();
    let data = null;
    try{ data = text ? JSON.parse(text) : null; }catch{ data = { raw:text }; }

    if(res.status === 401){
      localStorage.removeItem(APP_CONFIG.STORAGE_TOKEN_KEY);
      localStorage.removeItem(APP_CONFIG.STORAGE_USER_KEY);
      window.location.replace("./01-login.html");
      return;
    }
    if(!res.ok){
      const msg = (data && (data.message || data.error)) ? (data.message || data.error) : "حدث خطأ غير متوقع";
      throw new Error(msg);
    }
    return data;
  }
  return { request };
})();