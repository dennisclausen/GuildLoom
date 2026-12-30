# Suite contract 0.2 (historical)

For version 0.3, see [Implementation](IMPLEMENTATION.md). Applications, decisions and ledger entries are now local-only. Older references to their transmission or shared visibility describe version 0.2 exclusively.

Independent modules; Forever71619,Horde EU PvP. Load: Core,Protocol,Model,Transport,Features,Activities,Services,UI,SuiteUI,Bootstrap. Separate SavedVariable GuildLoomData schema1/per-network. Root owns Features/Activities/Core/Bootstrap/UI links. Agents own Services or SuiteUI exclusively. No remote claim grants authority; native own guild only. No automatic invitations/money transfers/public timer chat.

## Features (Root)

Records={kind,id,owner,guild,created,updated,revision,fields={strings...},deleted=bool}. id<=64 ASCII,ownerName-Realm,guildwhitelist,fields<=12 each<=256bytes,total4096,cap1000/kind. Kinds OFFICE,APPLICATION,DECISION,LEDGER,NOTICE,EVENT,CRAFT,GAME. Local-owner incoming spoof rejected. Start/Reconfigure; Receive(record,source) validates/merges newest,Changed,never republishes; source local/guild/reported. AllRecords/OwnRecords return copies. Self()=>name,guild. CanManage(guild) only own nativeGM. CanInvite native,CanBook native own rank0/1. Create(kind,fields),Update(id,fields),Delete(id) owner tombstone; local mutation persists and Services:Publish. List(kind,search) newest,Find(id),FormatRecord(record)=>title,detail. Return nil,error on validation.

Helpers: AssignOffice(name,title) OFFICE={name,title},GM only. Apply(targetGuild,note,role) APPLICATION={selfName,targetGuild,note,role}. AddCandidate(name,targetGuild,note,role) requires native invite permission own guild. Decide(applicationID,status,note) DECISION={id,accepted/rejected/withdrawn,note}; accept/reject target own guild and CanInvite,withdraw owner self. Invite(name) explicit native call,never automatic. Book(signedCopper,reason,reference) LEDGER={amountString,reason,reference},CanBook. ParseMoney(text) exact signed gold up to4decimals or g/s/c;FormatMoney(copper),LedgerBalance(guild) known reported entries only,ExportCSV(kind) copyable. PostNotice(text) NOTICE={text};AddEvent(title,whenText,place) EVENT={title,whenText,place};OfferCraft(profession,text) CRAFT={profession,text}. Public member listings.

## Activities (Root)

Rooms()=>{{id,label,description}} all/group/trade/officer. OpenRoom(id,text) native: all existing base,group/trade on-demand join,officer native OFFICER own guild. No crossguild private-room promise. OnEvent collects History(room,query)=>{name,text,time},newest,max100. ZoneGroups(search) from fresh Model=>{{zone,count,players}} sorted count/zone. OpenMap(zone) opens native map (only known current map available),nil,error if unavailable; no invented coordinates/layers. Games API follows Root message shortly; playable tactical local game with score history, honest locality, no stakes.

## Services (reference_review)

Own Services.lua + tests/services.lua. PrefixGLMS1. Defensive flat record codec (length-prefix or equivalent,no Lua deserialize),packet240,record4096,fields12,chunkpayload160,totalchunks<=80,incomplete<=16/TTL30. Incoming GUILD or WHISPER from confirmed Transport peer only. Remote owner/guild claims source reported,never powers. Calls Features:Receive. WHISPER can forward GUILD once; GUILD from own guild can send one endpoint per partner guild;dedupe/no loops. Paged OwnRecords request/response <=10records/page,bounded queue,retry,eventual resume (not silent backlog drop). Ownrecords creator may reach partner through own guild endpoint. Publish(record),Start(),Reconfigure(),OnEvent(event,...),Tick(),Status(). Reset oldnetworkbuffers. Timer0.25,restrictions/resultcodes. Don't edit Transport. Tests codec,limits,pagination/reconnect,duplicates,network changes. Record fields above stable.

## SuiteUI (ui agent)

Own SuiteUI.lua + tests/suite-ui.lua. 900x650 movable themed workspace, tabs Ämter,Räume,Bewerbungen,Kasse,Karte,Spiele,Pinnwand,Termine,Handwerk. Same two palettes. Root adds Suite button and /guildloom suite command. Create(),Toggle(tab),Refresh(); lazy after Features Start. Forms call APIs,clear error text;virtualized lists/scroll;owner/guild/source shown. Export copyable multiline dialog. Invite/Decide explicit clicks; role/finance buttons native permission explanation. Rooms viaActivities;mapzones+players/native map; games actual state/API follows. No fake functions or automatic actions. ns:Changed refresh only if created,no recursion.
