--[[
LuCI about menu by zzzz0317 for XiGuaPi V3 <https://github.com/zzzz0317/immortalwrt-xgp-auto-build/>
]]--
module("luci.controller.about", package.seeall)

function index()
    local page = node("admin", "about")
    page.title = _("关于")
    page.order = 90
    page.sysauth = "root"
    page.sysauth_authenticator = "htmlauth"
    page.index = true
    
    page = node("admin", "about", "github")
    page.title = _("⭐ 固件发布")
    page.target = call("action_zz_github")
    page.order = 10
    
    page = node("admin", "about", "support")
    page.title = _("📱 APP下载")
    page.target = call("action_app_download")
    page.order = 20
end

function action_zz_github()
    luci.http.redirect("https://github.com/shabi-6/MY-firmware")
end

function action_app_download()
    luci.http.redirect("https://github.com/shabi-6/MY-firmware/releases/tag/app-v3.3")
end
