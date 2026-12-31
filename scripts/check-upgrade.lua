-- Supply one or more unpacked release versions, or test all supported
-- GL4 releases. See docs/TEST-RESULTS.md for the git archive layout.
local versions={...}
if #versions==0 then
    versions={"0.4.0","0.5.0","0.6.0","0.7.0","0.8.0","1.0.0","1.0.1","1.1.0",
        "1.1.1","1.2.0","1.2.1","1.3.0","1.3.1","1.4.0","1.5.0","1.6.0"}
end
for _,v in ipairs(versions) do
    for _,oldHost in ipairs({true,false}) do
        local w,_,login=assert(loadfile("tests/access.lua"))("benchmark")
        local host=login("Host","stories",nil,nil,false,nil,nil,oldHost and v)
        local partner=login("Partner","ZDF Fernsehgarten",nil,nil,false,nil,nil,not oldHost and v)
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
