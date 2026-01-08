window.AUTH = (function(){
  function getUser(){
    try{ const raw = localStorage.getItem(APP_CONFIG.STORAGE_USER_KEY); return raw ? JSON.parse(raw) : null; }
    catch{ return null; }
  }
  function setSession(jwt, user){
    localStorage.setItem(APP_CONFIG.STORAGE_TOKEN_KEY, jwt);
    localStorage.setItem(APP_CONFIG.STORAGE_USER_KEY, JSON.stringify(user));
  }
  function clearSession(){
    localStorage.removeItem(APP_CONFIG.STORAGE_TOKEN_KEY);
    localStorage.removeItem(APP_CONFIG.STORAGE_USER_KEY);
  }
  function homeByRole(role){
    if(role === "employee") return "./03-emp-welcome.html";
    if(role === "manager") return "./09-mgr-dashboard.html";
    return "./16-sa-dashboard.html";
  }
  async function requireAuth(allowedRoles){
    const token = localStorage.getItem(APP_CONFIG.STORAGE_TOKEN_KEY);
    const user = getUser();
    if(!token || !user){
      window.location.replace("./01-login.html");
      return;
    }
    if(user.must_change_password && !window.location.pathname.endsWith("02-change-password.html")){
      window.location.replace("./02-change-password.html");
      return;
    }
    if(Array.isArray(allowedRoles) && allowedRoles.length && !allowedRoles.includes(user.role)){
      window.location.replace(homeByRole(user.role));
      return;
    }
    document.body.classList.remove("auth-locked");
    const splash = document.getElementById("authSplash");
    if(splash) splash.style.display="none";
    document.querySelectorAll("[data-user-name]").forEach(el=> el.textContent = user.full_name || "—");
  }
  function logout(){ clearSession(); window.location.replace("./01-login.html"); }
  return { getUser, setSession, clearSession, homeByRole, requireAuth, logout };
})();