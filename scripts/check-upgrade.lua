-- Local Lua 5.1 compatibility check against trusted archives of v0.4.0 to
-- v0.8.0. See docs/TEST-RESULTS.md for the git archive layout.
for minor=4,8 do
    local v="0."..minor..".0"
    for _,oldHost in ipairs({true,false}) do
        local w,_,login=assert(loadfile("tests/access.lua"))("benchmark")
        local host=login("Host","stories",nil,nil,false,nil,nil,oldHost and minor)
        local partner=login("Partner","ZDF Fernsehgarten",nil,nil,false,nil,nil,not oldHost and minor)
        local old=oldHost and host or partner
        assert(old.ns.VERSION==v)
        assert(host.ns.Access:Create(host.ns.db.label,host.ns.db.guilds,host.ns.Crypto.SHA256("offline QA profile")))
        assert(partner.ns.Access:Join(assert(host.ns.Access:Invite("member"))))
        w:Advance(15)
        assert(#host.ns.Model:Rows()==2 and #partner.ns.Model:Rows()==2)
        assert(host.ns.Access:Officer(partner.full,true))
        w:Advance(2)
        assert(host.ns.Access:Invite("guest","QA Guest",1,true,true))
        local note=assert(old.ns.Features:PostNotice("Test data"))
        old.ns.Model:SetFavorite("QA Favorite",true)
        local cfg=old.ns.Copy(old.ns.db);cfg.style="classic";cfg.sharing.stories={send={zone=false},receive={}}
        assert(old.ns:ApplyConfig(cfg))
        w:Advance(180)
        assert(#host.ns.Model:Rows()==2 and #partner.ns.Model:Rows()==2)
        local profile=old:logout()
        w:Advance(2)
        local alt=login("QA Alt",nil,profile,nil,true,"deDE")
        assert(alt.ns.Access:Active() and alt.ns.Access:Role()=="twink" and alt.ns.db.style=="classic")
        assert(not alt.ns:Allows("stories","zone","send"))
        local main=login(old.name,old.guild,alt:logout(),nil,true,"enUS")
        assert(main.ns.Access:Active() and main.ns.Access:Role()==(oldHost and "admin" or "officer"))
        assert(main.ns.Features:Find(note.id) and main.ns.Model:IsFavorite("QA Favorite"))
        main.e.SlashCmdList.GUILDLOOMCHAT("Test :heart:")
        assert(main.editor=="/7 Test :heart:")
        main.e.GuildLoom_ToggleMain()
        assert(main.ns.UI.window:IsShown())
        print(v.." mixed host="..tostring(oldHost).." pair, upgrade via guildless alt, main, saved role, notice, privacy, favorite, draft, keybinding OK")
    end
end
