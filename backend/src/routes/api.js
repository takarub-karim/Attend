const express = require("express");
const { authRequired } = require("../middleware/auth");
const router = express.Router();

router.get("/ping", authRequired(["employee","manager","super_admin"]), (req,res)=>{
  res.json({ ok:true, user:req.user });
});

// Stub endpoints - return 501 until you implement business logic.
const notImpl = (req,res)=>res.status(501).json({ message:"Not implemented yet" });

router.get("/employee/schedule", authRequired(["employee"]), notImpl);
router.get("/employee/day-details", authRequired(["employee"]), notImpl);
router.get("/employee/profile", authRequired(["employee"]), notImpl);
router.get("/employee/overtime-requests", authRequired(["employee"]), notImpl);
router.post("/employee/overtime-request", authRequired(["employee"]), notImpl);

router.get("/notifications", authRequired(["employee","manager","super_admin"]), notImpl);

router.get("/manager/dashboard/employees-status", authRequired(["manager"]), notImpl);
router.get("/manager/employees", authRequired(["manager"]), notImpl);
router.post("/manager/employees", authRequired(["manager"]), notImpl);
router.get("/manager/employee-details", authRequired(["manager"]), notImpl);
router.post("/manager/schedules/week", authRequired(["manager"]), notImpl);
router.get("/manager/overtime-requests", authRequired(["manager"]), notImpl);
router.post("/manager/overtime-requests/decide", authRequired(["manager"]), notImpl);
router.get("/manager/reports/summary", authRequired(["manager"]), notImpl);
router.get("/manager/settings", authRequired(["manager"]), notImpl);
router.post("/manager/settings", authRequired(["manager"]), notImpl);
router.post("/manager/employees/reset-password", authRequired(["manager"]), notImpl);
router.get("/manager/departments", authRequired(["manager"]), notImpl);

router.get("/super-admin/dashboard", authRequired(["super_admin"]), notImpl);
router.get("/super-admin/managers", authRequired(["super_admin"]), notImpl);
router.post("/super-admin/managers", authRequired(["super_admin"]), notImpl);
router.post("/super-admin/managers/reset-password", authRequired(["super_admin"]), notImpl);
router.post("/super-admin/managers/toggle", authRequired(["super_admin"]), notImpl);
router.get("/super-admin/users", authRequired(["super_admin"]), notImpl);
router.get("/super-admin/audit", authRequired(["super_admin"]), notImpl);
router.post("/super-admin/roles/change", authRequired(["super_admin"]), notImpl);
router.get("/super-admin/reports/overview", authRequired(["super_admin"]), notImpl);

router.get("/system/settings", authRequired(["super_admin"]), notImpl);
router.post("/system/settings", authRequired(["super_admin"]), notImpl);
router.post("/system/settings/policies", authRequired(["super_admin"]), notImpl);

module.exports = router;