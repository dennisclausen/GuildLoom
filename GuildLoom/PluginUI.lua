local _,ns=...
local L,W,P=ns.L,ns.UI.Widgets,ns.Plugins
local V={page=1}
ns.PluginUI=V
local unpack=unpack or table.unpack
local function label(f,x,y,width,size,caption)
    local text=W.text(f,size,"TOPLEFT",x,-y,width)
    text:SetJustifyH("LEFT");text:SetText(caption or "")
    return text
end

local function build()
    local f=W.surface("Frame","GuildLoomPlugins",UIParent)
    f:Hide();f:SetSize(710,370);f:SetFrameStrata("HIGH");f:SetPoint("CENTER");W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomPlugins" end
    ns.UI:AddBackButton(f,568)
    f.close=W.button(f,"×",28,666,-13,function() f:Hide() end)
    f.title=label(f,22,14,500,21,"GuildLoom  /  "..L["Plugins"])
    f.subtitle=label(f,22,49,667,13)
    f.cards={}
    for i=1,4 do
        local card=W.surface("Frame",nil,f)
        card:SetPoint("TOPLEFT",17,-76-(i-1)*112);card:SetSize(676,102)
        card.title=label(card,16,12,395,16)
        card.info=label(card,16,40,400,12)
        card.info:SetWordWrap(true);card.info:SetHeight(49);if card.info.SetJustifyV then card.info:SetJustifyV("TOP") end
        card.state=label(card,432,17,220,12)
        card.toggle=W.button(card,"",105,432,-51,function()
            if card.plugin then P:SetEnabled(card.plugin.id,not card.plugin.enabled) end
        end)
        card.open=W.button(card,L["Open"],105,551,-51,function()
            if card.plugin then P:Open(card.plugin.id) end
        end)
        f.cards[i]=card
    end
    local footer=CreateFrame("Frame",nil,f)
    footer:SetSize(674,40);footer:SetPoint("BOTTOMLEFT",18,11)
    f.hint=label(footer,4,9,488,12,L["Disabling a plugin keeps its saved data."])
    f.prev=W.button(footer,"<",32,532,-5,function() V.page=V.page-1;V:Refresh() end)
    f.page=label(footer,564,11,78,12);f.page:SetJustifyH("CENTER")
    f.next=W.button(footer,">",32,642,-5,function() V.page=V.page+1;V:Refresh() end)
    f:SetScript("OnShow",function() V:Refresh() end)
    f:RegisterEvent("UI_SCALE_CHANGED");f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent",function() V:Refresh() end)
    V.window=f
end
function V:Refresh()
    local f=self.window
    if not f or not f:IsShown() then return end
    if not P:Active() then f:Hide();return end
    local p=W.theme()
    local pages=math.max(1,math.ceil(#P.list/4))
    self.page=math.max(1,math.min(pages,self.page))
    local first=(self.page-1)*4
    f:SetHeight(133+math.max(1,math.min(4,#P.list-first))*112)
    W.fit(f);W.skin(f,"window");W.skin(f.close,"close");W.skin(f.loomBack,"button")
    f.title:SetFont(p.heading,21,"")
    f.subtitle:SetText(ns:SafeText(ns.db.label));f.subtitle:SetTextColor(unpack(p.accent))
    f.hint:SetTextColor(unpack(p.muted))
    f.prev:SetShown(pages>1);f.next:SetShown(pages>1);f.page:SetShown(pages>1)
    f.page:SetText(self.page.." / "..pages);f.prev:SetEnabled(self.page>1);f.next:SetEnabled(self.page<pages)
    for i,card in ipairs(f.cards) do
        local m=P.list[first+i]
        card.plugin=m;card:SetShown(m~=nil)
        if m then
            W.skin(card,"card");W.skin(card.toggle,"button");W.skin(card.open,m.enabled and "primary" or "quiet")
            card.title:SetFont(p.heading,16,"");card.title:SetText(ns:SafeText(m.title))
            card.info:SetText(ns:SafeText(m.description or ""));card.info:SetTextColor(unpack(p.muted))
            local missing=m.enabled and m==ns.LootCouncil and not m:Available()
            card.state:SetText(m.failed and L["Stopped after an error"] or missing and L["RCLootCouncil not loaded"]
                or (m.enabled and L["Enabled"] or L["Disabled"]))
            card.state:SetTextColor(unpack((m.failed or missing) and p.gold or m.enabled and p.accent or p.muted))
            card.toggle.label:SetText(m.enabled and L["Disable"] or L["Enable"])
            card.open:SetEnabled(m.enabled and m.Open~=nil)
        end
    end
end
function V:Open(id)
    if not P:Active() then return end
    if not self.window then build() end
    for i,m in ipairs(P.list) do if m.id==id then self.page=math.ceil(i/4) end end
    ns.UI:Present(self.window)
    self:Refresh()
end
