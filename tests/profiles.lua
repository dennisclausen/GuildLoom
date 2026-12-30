-- Membership-scoped display preferences. Only the authenticated WoW sender
-- owns a profile. No display choice can change an access or action target.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local function clients() return assert(loadfile("tests/access.lua"))("benchmark") end
local function has(api,name,wantNickname,wantMain)
    local nickname,main=api:Profile(name)
    return nickname==wantNickname and main==wantMain
end
local function countPackets(world,sender,target)
    local n=0
    for _,packet in ipairs(world.sent) do
        if packet.prefix=="GLA4" and packet.data:sub(1,2)=="N|"
            and (not sender or sender==packet.sender) and (not target or target==packet.target) then n=n+1 end
    end
    return n
end

do
    local world,setup,login=clients()
    local owner,member=setup(1,120)
    local a,b=owner.ns.Access,member.ns.Access
    world:Advance(10)
    check(a:Peer(member.full) and b:Peer(owner.full) and countPackets(world)==0,"default profiles cost no packets")
    check(#b:ProfileCharacters()==1 and b:ProfileCharacters()[1]==member.full,"known peers are never selectable characters")
    local choice=b:ProfileCharacters()
    choice[1]=owner.full
    check(not b:SetProfile("Fake",owner.full) and not b:SetProfile("Fake",false),"reject unrelated main, including a modified picker")
    check(b:Nickname("  Jörg   O’Neil  ")=="Jörg O’Neil" and b:Nickname(" ")=="","normalize optional display text")
    check(b:Nickname(string.rep("Ü",20)) and not b:Nickname(string.rep("Ü",21)),"count UTF-8 letters rather than bytes")
    for _,bad in ipairs({"|cff00ff00Green","Mira: hi","[GM]","A%1","a\nb","x\t","Mira|N","(60)","----",
        "A\226\128\139B","A\226\128\174B","A\194\173B","A\195","\128","A\0B",false,123}) do
        check(not b:Nickname(bad),"reject markup, invisible text, malformed UTF-8 and invalid input")
    end
    member.locked=true
    assert(b:SetProfile("Old",member.full))
    world:Advance(2)
    check(countPackets(world)==0 and has(b,nil,"Old",member.full),"local preferences are available during a chat pause")
    member.locked=false
    assert(b:SetProfile("New",member.full))
    assert(b:SetProfile("Gärtner",member.full))
    assert(b:SetProfile("Gärtner",member.full))
    world:Advance(4)
    check(countPackets(world)==1 and has(a,member.full,"Gärtner",member.full),"save bursts send only the final choice")
    check(not b:SetProfile("[GM]",nil) and has(b,nil,"Gärtner",member.full),"validation never partly changes a saved profile")
    local rows=owner.ns.Model:RosterRows({search="Gärtner"})
    check(#rows==1 and rows[1].name==member.full and rows[1].displayMain==member.full,"nickname search retains the original action target")
    world:Advance(70)
    check(has(a,member.full,"Gärtner",member.full) and countPackets(world)==1,"peer proof renewal preserves the profile without a new broadcast")
    local packet="N|"..a.account.id.."|Spoof|"
    a:Receive(packet,"WHISPER","Outsider-TestRealm")
    a:Receive(packet,"GUILD",member.full)
    a:Receive(packet..owner.full.."|extra","WHISPER",member.full)
    a:Receive("N|"..a.account.id.."|[Bad]|","WHISPER",member.full)
    a:Receive(packet.."[Invalid]-TestRealm","WHISPER",member.full)
    check(has(a,"Outsider-TestRealm") and has(a,member.full,"Gärtner",member.full),"reject unauthorized, malformed and misrouted profiles")
    assert(a:Officer(member.full,true))
    world:Advance(2)
    local alt=login("Alt",nil,member:logout())
    local z=alt.ns.Access
    check(z:Role()=="twink" and has(z,nil,"Gärtner",member.full),"guildless alt restores the account's display profile")
    local names=z:ProfileCharacters()
    check(#names==2 and names[1]==alt.full and names[2]==member.full,"own list contains only the current alt and previous login")
    assert(z:SetProfile("Gärtner",alt.full))
    world:Advance(12)
    check(has(a,member.full) and has(a,alt.full,"Gärtner",alt.full),"logout drops the old profile, new peers receive the selected main")
    check(a:Peer(alt.full).main==member.full and z.account.main==member.full
        and not z:Can("invite") and not a:PeerCan(alt.full,"invite"),"display main cannot transfer an officer's authority")
    local main=login(member.name,member.guild,alt:logout(),nil,true)
    local m=main.ns.Access
    world:Advance(12)
    check(m:Can("invite") and has(m,nil,"Gärtner",alt.full) and has(a,main.full,"Gärtner",alt.full),
        "the original main keeps its role and preference after relogging")
    assert(m:SetProfile("",alt.full))
    world:Advance(3)
    check(has(a,main.full,nil,alt.full),"display main and nickname are independent")
    assert(m:SetProfile("",nil))
    m.nextCheck=0;m:Tick()
    main.locked=true
    world:Advance(37)
    check(has(a,main.full,nil,alt.full) and has(m,nil),"a paused chat delays delivery of an explicit clear")
    main.locked=false
    world:Advance(5)
    check(has(a,main.full) and has(m,nil),"a queued clear survives a chat pause longer than the ordinary packet TTL")
    assert(m:SetProfile("Gärtner",alt.full))
    world:Advance(4)
    main.ns.UI:OpenProfile()
    local dialog=main.ns.UI.profile
    dialog.nickname:SetText("Draft")
    assert(a:Block(alt.full,true))
    check(has(a,main.full,"Gärtner"),"blocking a display main immediately removes the cached association")
    a:Receive("N|"..a.account.id.."|Gärtner|"..alt.full,"WHISPER",main.full)
    check(has(a,main.full,"Gärtner"),"late packets cannot restore a blocked main")
    world:Advance(5)
    check(m:Can("invite") and has(m,nil,"Gärtner") and #m:ProfileCharacters()==1,
        "blocking an alt clears that selection without losing the account name or role")
    check(dialog:IsShown() and not dialog.selected and #dialog.characters==1 and dialog.nickname:GetText()=="Draft",
        "the open picker drops a newly blocked character and keeps unsaved text")
    main.click(dialog.cancel)
    local original,failures=main.e.C_ChatInfo.SendAddonMessage,0
    main.e.C_ChatInfo.SendAddonMessage=function(prefix,data,...)
        if prefix=="GLA4" and data:sub(1,2)=="N|" and failures<4 then failures=failures+1;return 1 end
        return original(prefix,data,...)
    end
    assert(m:SetProfile("",nil))
    world:Advance(4)
    check(failures==4 and has(a,main.full,"Gärtner"),"stop immediate retries after four send failures")
    world:Advance(125)
    check(has(a,main.full) and a:Peer(main.full),"peer verification retries a failed clear")
    local old=main:logout()
    old.GuildLoomAccess.accounts[m.scope].profile={nickname="|Tunsafe",characters=false,displayMain=owner.full}
    local repaired=login(main.name,main.guild,old)
    check(repaired.ns.Access:Can("invite") and has(repaired.ns.Access,nil),"damaged optional settings never invalidate membership")
end

do
    local world,setup,login=clients()
    local owner,member=setup(1,121)
    local a,b=owner.ns.Access,member.ns.Access
    local guest=login("Visitor",nil)
    local g=guest.ns.Access
    check(not g:SetProfile("Visitor") and #g:ProfileCharacters()==0,"no active membership exposes no profile")
    assert(g:Join(assert(a:Invite("guest",guest.full,1,false,false))))
    world:Advance(12)
    assert(g:SetProfile("Visitor",nil))
    assert(a:SetProfile("Owner",owner.full))
    world:Advance(4)
    check(g:Active() and not g:Can("roster") and has(g,nil,"Visitor") and not g:SetProfile("Visitor",owner.full),
        "a chat-only guest can personalize locally but cannot pick another main")
    check(countPackets(world,guest.full)==0 and countPackets(world,nil,guest.full)==0 and has(a,guest.full)
        and has(g,owner.full),"chat-only guests neither send nor receive shared profiles")
    local sent=countPackets(world,owner.full,member.full)
    assert(a:SetProfile("Queued",nil))
    a.nextCheck=0;a:Tick()
    owner.ns.db.sharing[member.guild:lower()]={send={roster=false}}
    world:Advance(2)
    check(countPackets(world,owner.full,member.full)==sent,"permissions are checked again at send time")
    assert(a:SetProfile("Do not send",nil))
    world:Advance(3)
    check(countPackets(world,owner.full,member.full)==sent,"per-guild send opt-out suppresses profile publication")
    member.ns.db.sharing[owner.guild:lower()]={receive={roster=false}}
    a:Receive("N|"..a.account.id.."|Visitor|","WHISPER",guest.full)
    b:Receive("N|"..b.account.id.."|Incoming|","WHISPER",owner.full)
    check(has(b,owner.full) and has(a,guest.full),"receive rules apply to both new and cached displays")
    owner.ns.db.sharing={}
    member.ns.db.sharing={}
    assert(a:SetProfile("Owner",nil))
    world:Advance(3)
    check(has(b,owner.full,"Owner"),"authorized updates resume")
    local reader=login("Reader",nil)
    local r=reader.ns.Access
    assert(r:Join(assert(a:Invite("guest",reader.full,1,true,false))))
    world:Advance(12)
    check(has(r,owner.full,"Owner") and #r:ProfileCharacters()==1 and not r:SetProfile("Scout",owner.full),
        "a roster guest sees shared displays but can pick only the invited character")
    assert(r:SetProfile("Scout",reader.full))
    world:Advance(3)
    a:Receive("N|"..a.account.id.."|Spoof|"..owner.full,"WHISPER",reader.full)
    check(has(a,reader.full,"Scout",reader.full) and not a:PeerCan(reader.full,"invite"),
        "a guest cannot publish another character as main or gain privileges")
    assert(a:Block(member.full,true))
    world:Advance(3)
    check(has(b,owner.full) and has(a,member.full) and not b:Active(),"revocation clears live profile state")
end

do
    local world,_,login=clients()
    local rules={region=3,pvp=true,senderSuffix="-HiddenRealm"}
    local owner=login("Mira North","stories",nil,nil,false,"deDE","Horde",nil,rules)
    local member=login("Gerd West","ZDF Fernsehgarten",nil,nil,false,"enUS","Horde",nil,rules)
    local a,b=owner.ns.Access,member.ns.Access
    assert(a:Create(owner.ns.db.label,owner.ns.db.guilds,owner.ns.Crypto.SHA256("offline regional profile fixture")))
    assert(a:SetProfile("Miri",owner.full))
    assert(b:Join(assert(a:Invite("member"))))
    world:Advance(12)
    check(has(b,owner.full,"Miri","Mira North"),"regional names retain surnames and ignore transport realm suffixes")
    local _,err=a:SetProfile("Miri",member.full)
    check(err and err:find("Charakter",1,true),"profile validation is localized to the client's language")
    local other=login("Mira Alliance",nil,owner:logout(),nil,false,"enUS","Alliance",nil,rules)
    check(not other.ns.Access:Active() and has(other.ns.Access,nil),"local choices do not cross faction scope")
end
print("Player profiles: "..checks.." checks passed")
