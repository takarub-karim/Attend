const jwt = require("jsonwebtoken");

function authRequired(roles = []){
  return (req,res,next)=>{
    const h = req.headers.authorization || "";
    const token = h.startsWith("Bearer ") ? h.slice(7) : null;
    if(!token) return res.status(401).json({ message:"Unauthorized" });

    try{
      const payload = jwt.verify(token, process.env.JWT_SECRET);
      req.user = payload;
      if(roles.length && !roles.includes(payload.role)){
        return res.status(403).json({ message:"Forbidden" });
      }
      next();
    }catch{
      return res.status(401).json({ message:"Unauthorized" });
    }
  };
}

module.exports = { authRequired };