local addon=...
if not GuildLoom_BundledPlugin then return end
local ns=GuildLoom_BundledPlugin(addon)
if not ns then return end
local L,W=ns.L,ns.UI.Widgets
local unpack=unpack or table.unpack
local V={page=1}
ns.ChessStandingsUI=V

local PER_PAGE,ROW_HEIGHT=10,31
local columns={
    {"rank",L["Rank"],8,54,"CENTER"},
    {"name",L["Player"],78,229,"LEFT"},
    {"elo",L["Elo"],317,74,"RIGHT"},
    {"wins",L["Wins"],412,81,"RIGHT"},
    {"losses",L["Losses"],506,95,"RIGHT"},
    {"draws",L["Draws"],614,84,"RIGHT"},
}
local function label(parent,value,x,y,width,size,align)
    local o=W.text(parent,size,"TOPLEFT",x,-y,width)
    o:SetJustifyH(align or "LEFT")
    o:SetText(value)
    return o
end

local function turn(step)
    V.page=V.page+step
    V:Refresh()
end

local function build()
    local f=W.surface("Frame","GuildLoomChessStandingsWindow",UIParent)
    f:Hide();f:SetWidth(754);f:SetFrameStrata("HIGH");f:SetPoint("CENTER")
    W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomChessStandingsWindow" end
    ns.UI:AddBackButton(f,610)
    f.close=W.button(f,"×",28,710,-13,function() f:Hide() end)
    f.crown=W.icon(f,"office",24,"TOPLEFT",20,-14)
    f.title=label(f,L["Chess leaderboard"],54,11,280,21)
    f.summary=label(f,"",338,17,252,14,"RIGHT")
    f.network=label(f,"",20,48,475,13)
    f.count=label(f,"",502,48,232,13,"RIGHT")
    f.panel=W.surface("Frame",nil,f)
    f.panel:SetPoint("TOPLEFT",16,-76);f.panel:SetWidth(722)
    for _,col in ipairs(columns) do
        f.panel[col[1]]=label(f.panel,col[2],col[3],9,col[4],13,col[5])
    end
    f.rows={}
    for i=1,PER_PAGE do
        local row=CreateFrame("Frame",nil,f.panel)
        row:SetSize(718,ROW_HEIGHT);row:SetPoint("TOPLEFT",2,-34-(i-1)*ROW_HEIGHT)
        row.marker=row:CreateTexture(nil,"ARTWORK")
        row.marker:SetSize(3,ROW_HEIGHT);row.marker:SetPoint("LEFT")
        for _,col in ipairs(columns) do
            row[col[1]]=label(row,"",col[3]-2,7,col[4],14,col[5])
        end
        f.rows[i]=row
    end
    f.empty=label(f.panel,L["No rated games yet"],20,72,682,17,"CENTER")
    f.prompt=label(f.panel,L["Finish a chess game to enter the standings."],20,101,682,13,"CENTER")
    local footer=CreateFrame("Frame",nil,f)
    footer:SetSize(714,40);footer:SetPoint("BOTTOMLEFT",20,9)
    f.hint=label(footer,L["Each member appears once under their main character. Offline scores reflect the last shared result."],0,0,422,12)
    f.hint:SetWordWrap(true)
    f.jump=W.button(footer,L["My rank"],100,438,-4,function()
        if V.myPage then V.page=V.myPage;V:Refresh() end
    end)
    f.prev=W.button(footer,"<",32,554,-4,function() turn(-1) end)
    f.pages=label(footer,"",588,9,92,13,"CENTER")
    f.next=W.button(footer,">",32,682,-4,function() turn(1) end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(_,delta) turn(delta>0 and -1 or 1) end)
    f:SetScript("OnHide",function()
        V.page,V.myPage=1,nil
    end)
    V.window=f
end

local function renderRow(row,item,index,p)
    row:SetShown(item~=nil)
    row.mine=item and item.mine or false
    if not item then return end
    W.stripe(row,index,row.mine)
    row.marker:SetShown(row.mine)
    row.marker:SetColorTexture(unpack(p.accent))
    for _,col in ipairs(columns) do
        local key=col[1]
        local cell=row[key]
        local color=key=="rank" and (item.rank==1 and p.gold or p.muted)
            or key=="elo" and p.accent or p.text
        cell:SetTextColor(unpack(row.mine and p.accent or color))
        cell:SetText(key=="name" and ns:SafeText(item.name) or tostring(item[key]))
    end
end

function V:Refresh()
    local f=self.window
    if not f or not f:IsShown() then return end
    if not ns.Access:Can("other") or not ns.ChessMatch:Enabled() then f:Hide();return end
    local items,p=ns.ChessStandings:Rows(),W.theme()
    local pages=math.max(1,math.ceil(#items/PER_PAGE))
    self.page=math.min(pages,math.max(1,self.page))
    local mine
    self.myPage=nil
    for i,item in ipairs(items) do
        if item.mine then
            mine=item
            self.myPage=math.ceil(i/PER_PAGE)
            break
        end
    end
    local height=36+math.min(PER_PAGE,math.max(4,#items))*ROW_HEIGHT
    f.panel:SetHeight(height)
    f:SetHeight(height+138)
    W.fit(f);W.skin(f,"window");W.skin(f.panel,"card")
    W.skin(f.loomBack,"button");W.skin(f.close,"close")
    f.crown:SetVertexColor(unpack(p.gold))
    f.title:SetFont(p.heading,21,"")
    f.summary:SetText(mine and string.format(L["Your rank · %d · %d Elo"],mine.rank,mine.elo) or L["Unranked"])
    f.summary:SetTextColor(unpack(mine and p.accent or p.muted))
    f.network:SetText(ns:SafeText(ns.db.label))
    f.count:SetText(string.format(L["Ranked players · %d"],#items))
    f.empty:SetShown(#items==0);f.prompt:SetShown(#items==0)
    f.empty:SetFont(p.heading,17,"")
    for _,o in ipairs({f.network,f.count,f.prompt,f.hint}) do o:SetTextColor(unpack(p.muted)) end
    for _,col in ipairs(columns) do
        f.panel[col[1]]:SetTextColor(unpack(col[1]=="elo" and p.accent or p.muted))
    end
    for i,row in ipairs(f.rows) do
        renderRow(row,items[(self.page-1)*PER_PAGE+i],i,p)
    end
    f.jump:SetShown(self.myPage~=nil and self.myPage~=self.page)
    f.prev:SetEnabled(self.page>1);f.next:SetEnabled(self.page<pages)
    f.pages:SetText(self.page.." / "..pages)
    W.skin(f.jump,"tab",true);W.skin(f.prev,"button");W.skin(f.next,"button")
end

function V:Open()
    if not ns.Access:Can("other") then ns:Print(L["Access restricted"]);return end
    if not ns.ChessMatch:Enabled() then ns.Plugins:Open("games");return end
    if not self.window then build() end
    ns.UI:Present(self.window)
    self:Refresh()
end
