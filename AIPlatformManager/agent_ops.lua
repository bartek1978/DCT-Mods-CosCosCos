-- A dedicated Agent Ops page, constructed from public UMG controls and the
-- game's own ModKit style. No dependency on another mod's presentation code.
return function(api)
    local ui = DCT.ui
    local pl = DCT.language() == "pl"
    local function tr(en,polish) return pl and polish or en end
    local title = "AI Platform Manager"
    local subtitle = tr("Dedicated AI workload, rack groups and model", "Oddzielna produkcja AI, grupy racków i model")
    local S = {mode="racks",rows={},buttons={}}
    local seq=0
    local stamp=tostring(os.time()).."_"..tostring(math.floor(os.clock()*1000))
    local function try(fn) local ok,value=pcall(fn);if ok then return value end end
    local function valid(w) return w~=nil and DCT.valid(w) end
    local function id(w) return valid(w) and try(function() return w:GetAddress() end) or nil end
    local function class(w) return valid(w) and try(function() return w:GetClass():GetFName():ToString() end) end
    local function new(kind,outer)
        seq=seq+1
        local w=StaticConstructObject(StaticFindObject("/Script/UMG."..kind),outer,FName("AIPM_"..kind.."_"..stamp.."_"..seq))
        assert(valid(w),"Cannot construct "..kind)
        return w
    end
    local function pad(l,t,r,b) return {Left=l,Top=t,Right=r,Bottom=b} end
    local function text(t,value) if valid(t) then t:SetText(FText(tostring(value or ""))) end end
    local function label(outer,value,size,color,face) return ui.text(outer,tostring(value or ""),size,color,face) end
    local function row(parent,child,weight,margin)
        local slot=parent:AddChildToHorizontalBox(child)
        slot:SetVerticalAlignment(2)
        if weight then slot:SetSize({SizeRule=1,Value=weight}) end
        if margin then slot:SetPadding(margin) end
        return slot
    end
    local function col(parent,child,fill,margin)
        local slot=parent:AddChildToVerticalBox(child)
        if fill then slot:SetSize({SizeRule=1,Value=1}) end
        if margin then slot:SetPadding(margin) end
        return slot
    end
    local function card(outer,fill,outline,margin)
        local style=ui.style();local panel=style.panels and style.panels[1]
        return ui.box(outer,fill or (panel and panel.fill) or style.InputFill,
            outline or (panel and panel.outline) or style.InputOutline,style.CornerRadius or 12,1,margin or pad(14,12,14,12))
    end
    local function glyphText(outer,glyph,size,color)
        local t=label(outer,utf8.char(glyph),size,color,"Regular")
        local ok,err=pcall(function()
            local font=StaticFindObject("/Game/DCT/UI/Fonts/F_DCT_Icons.F_DCT_Icons")
            assert(valid(font),"icon font not found")
            t.Font.FontObject=font;t.Font.TypefaceFontName=FName("Regular")
        end)
        if not ok then DCT.warn("AI Platform: icon font unavailable, glyph 0x%X stays text (%s)",glyph,tostring(err)) end
        return t
    end
    local function tint(t,color) if valid(t) then try(function() t:SetColorAndOpacity({SpecifiedColor=color,ColorUseRule=0}) end) end end
    local function action(outer,value,fn,primary,kind,icon)
        local style=ui.style();local tab=kind=="tab"
        local base=style.buttons and style.buttons[tab and 2 or (primary and 0 or 1)]
        local fill=base and base.fill or (primary and style.Accent or style.InputFill)
        local hover=base and base.hover or style.AccentBright
        local box=ui.box(outer,fill,base and base.outline or style.InputOutline,style.SmallCornerRadius or 8,1,pad(12,9,12,9))
        local caption=label(outer,value,tab and (style.SmallSize or 15) or (style.BodySize or 17),base and base.text or style.Text,"SemiBold")
        local glyph
        local content
        if icon then
            glyph=glyphText(outer,icon,tab and 20 or 16,style.TextSubtle)
            local line=new("HorizontalBox",outer)
            row(line,glyph,nil,pad(0,0,8,0))
            row(line,caption)
            content=line
        else
            content=caption
        end
        -- Hover/selected jako nakładka: kolory Bordera ustawiane tylko przed
        -- pokazaniem (rack-menu-spec.md §1); w runtime przełączamy widoczność.
        -- Podświetlenie dodane PIERWSZE, więc rysuje się POD treścią przycisku.
        local overlay=new("Overlay",outer)
        -- tylko tło: bez obrysu (przezroczysty), żeby nie dublować obrysu boxa
        local hl=ui.box(outer,hover,{R=0,G=0,B=0,A=0},style.SmallCornerRadius or 8,1,pad(0,0,0,0))
        hl:SetVisibility(1)
        overlay:AddChildToOverlay(hl)
        local slot=overlay:AddChildToOverlay(content);slot:SetHorizontalAlignment(2);slot:SetVerticalAlignment(2)
        box:SetContent(overlay)
        box:SetHorizontalAlignment(2);box:SetVisibility(0)
        return {box=box,hl=hl,label=caption,glyph=glyph,tab=tab,glyphColor=base and base.text or style.Text,
            text=base and base.text or style.Text,run=fn,fill=fill,hover=hover,selected=false,last=nil}
    end
    local function paint(button,on)
        if not button or not valid(button.box) then return end
        if button.last==on then return end
        button.last=on
        if valid(button.hl) then button.hl:SetVisibility(on and 0 or 1) end
        local st=ui.style()
        if button.tab then
            tint(button.label,on and st.AccentBright or button.text)
            if button.glyph then tint(button.glyph,on and st.AccentBright or st.TextSubtle) end
        elseif button.glyph then
            tint(button.glyph,on and st.AccentBright or button.glyphColor)
        end
    end
    local function hover(w) return valid(w) and try(function() return w:IsHovered() end)==true end
    local function console()
        -- The main menu has a different HUD class. UE4SS 0.8.6 may expose an
        -- invalid HUD field there, so defer all Agent Ops inspection to a save.
        local gs=DCT.game_state()
        if not valid(gs) then return nil end
        local pc=DCT.player();if not valid(pc) then return nil end
        local hud=try(function() return pc:GetHUD() end);if not valid(hud) then return nil end
        local c=try(function() return hud.AgentConsoleWidget end)
        if not valid(c) then return nil end
        local open=try(function() return hud:IsAgentConsoleOpen() end)
        if open==nil then open=try(function() return c:IsInViewport() and c:IsVisible() end) end
        return c,open==true
    end
    local function navigation(c)
        local rail=try(function() return c.Rail end)
        if not valid(rail) then return nil end
        local entries={};local group,last
        try(function() rail.Items:ForEach(function(_,entry)
            local item=entry:get();if valid(item) then
                entries[#entries+1]=item
                if item:GetVisibility()~=1 then last=item;group=item:GetParent() end
            end
        end) end)
        if not valid(group) or class(group)~="VerticalBox" then return nil end
        return group,entries,last
    end
    local function remove(w) if valid(w) then pcall(function() w:RemoveFromParent() end) end end
    local function ownTag(w,prefix)
        local tag=valid(w) and try(function() return w:GetFName():ToString() end)
        return type(tag)=="string" and tag:find(prefix,1,true)==1
    end
    local function navTab(c)
        local group,native,last=navigation(c);if not group then return false end
        for i=group:GetChildrenCount()-1,0,-1 do
            local child=group:GetChildAt(i)
            if ownTag(child,"AIPM_SizeBox_") and id(child)~=id(S.tab and S.tab.root) then remove(child) end
        end
        if S.tab and id(try(function() return S.tab.root:GetParent() end))==id(group) then return true end
        local outer=group:GetOuter();local style=ui.style()
        local root=new("SizeBox",outer);root:SetHeightOverride(math.max(42,try(function() return last:GetDesiredSize().Y end) or 42))
        local button=action(outer,title,nil,false,"tab",0xE2BD)
        button.box:SetHorizontalAlignment(0)
        root:SetContent(button.box);local slot=group:AddChildToVerticalBox(root)
        local nativePad=try(function() return last.Slot.Padding end)
        slot:SetPadding(nativePad and pad(nativePad.Left,nativePad.Top,nativePad.Right,nativePad.Bottom) or pad(0,2,0,2))
        root:SetVisibility(0)
        S.tab={root=root,button=button,group=group}
        return true
    end
    local function putPage(c,widget)
        local holder=c.Pages:GetParent();local kind=class(holder)
        assert(valid(holder) and (kind=="Overlay" or kind=="VerticalBox"),"Unsupported Agent Ops page container")
        if kind=="Overlay" then
            local slot=holder:AddChildToOverlay(widget);slot:SetHorizontalAlignment(0);slot:SetVerticalAlignment(0)
        else
            local slot=holder:AddChildToVerticalBox(widget);slot:SetSize({SizeRule=1,Value=1})
        end
        return holder
    end
    local function headerForeign(c)
        local h=try(function() return c.Header end);if not valid(h) then return false end
        local real=try(function() return h.TitleBox:GetContent() end)
        local current=id(try(function() return h.TitleText end))
        local own=S.header and S.header.TitleText and id(S.header.TitleText.proxy)
        return current~=nil and id(real)~=nil and current~=id(real) and current~=own
    end
    local function takeHeader(c)
        local h=c.Header;S.header={}
        for field,value in pairs({TitleText=title,SubtitleText=subtitle}) do
            local visible=try(function() return h[field] end)
            if valid(visible) then
                local proxy=new("TextBlock",h:GetOuter())
                local previous=try(function() return visible:GetText():ToString() end) or ""
                proxy:SetText(FText(previous));h[field]=proxy
                if id(h[field])==id(proxy) then S.header[field]={real=visible,proxy=proxy,previous=previous};text(visible,value) end
            end
        end
        local glyph=try(function() return h.TileGlyph end)
        if valid(glyph) then
            local ok,err=pcall(function()
                local font=StaticFindObject("/Game/DCT/UI/Fonts/F_DCT_Icons.F_DCT_Icons")
                assert(valid(font),"icon font not found")
                glyph:SetText(FText(utf8.char(0xE2BD)))
                glyph.Font.FontObject=font
                glyph.Font.TypefaceFontName=FName("Regular")
                glyph.Font.Size=22
                glyph:SetColorAndOpacity({SpecifiedColor=ui.style().AccentBright,ColorUseRule=0})
            end)
            if not ok then DCT.warn("AI Platform: header TileGlyph not styled (%s)",tostring(err)) end
        end
    end
    local function returnHeader(c)
        local h=try(function() return c.Header end)
        for field,pair in pairs(S.header or {}) do
            if valid(h) and id(try(function() return h[field] end))==id(pair.proxy) and valid(pair.real) then
                local value=try(function() return pair.proxy:GetText():ToString() end) or pair.previous
                h[field]=pair.real;text(pair.real,value)
            end
        end
        S.header=nil
    end
    local function keepHeader(c)
        if headerForeign(c) then return false end
        local h=c.Header
        for field,copy in pairs(S.header or {}) do
            if id(h[field])~=id(copy.proxy) then return false end
            local value=field=="TitleText" and title or subtitle
            if try(function() return copy.real:GetText():ToString() end)~=value then text(copy.real,value) end
        end
        return true
    end

    local refresh,release
    local function notify(ok,message) DCT.toast(tostring(message),ok and "success" or "warning"); if refresh then refresh() end end
    local function pickModel(direction)
        local v=api.stats();local list=api.models();if #list==0 then return end
        local ids={-1};for _,item in ipairs(list) do ids[#ids+1]=item.id end
        local at=1;for i,x in ipairs(ids) do if x==v.selectedModel then at=i end end
        local nextId=ids[(at-1+direction)%#ids+1];local ok,msg=api.setModel(nextId);notify(ok,msg)
    end
    local function selectMode(mode) S.mode=mode;refresh() end
    local function appendAction(parent,outer,value,fn,weight,primary,kind,icon)
        local a=action(outer,value,fn,primary,kind,icon);row(parent,a.box,weight,pad(3,0,3,0));S.buttons[#S.buttons+1]=a;return a
    end
    local function kpi(parent,outer,caption,color,isModel,icon)
        local st=ui.style();local container=card(outer);local stack=new("VerticalBox",outer)
        local head=new("HorizontalBox",outer)
        if icon then row(head,glyphText(outer,icon,20,st.TextSubtle),nil,pad(0,0,8,0)) end
        row(head,label(outer,caption,st.SmallSize or 15,st.TextSubtle,"SemiBold"))
        col(stack,head)
        local value=label(outer,"—",st.PageTitleSize or 24,color,"Bold")
        if isModel then
            local controls=new("HorizontalBox",outer)
            appendAction(controls,outer,"",function() pickModel(-1) end,nil,false,nil,0xE5CB)
            row(controls,value,1,pad(5,0,5,0))
            appendAction(controls,outer,"",function() pickModel(1) end,nil,false,nil,0xE5CC)
            col(stack,controls,false,pad(0,7,0,0))
        else col(stack,value,false,pad(0,8,0,0)) end
        local hint=label(outer,"",st.CaptionSize or 13,st.TextMuted,"Regular");col(stack,hint,false,pad(0,5,0,0))
        container:SetContent(stack);row(parent,container,1,pad(0,0,10,0))
        return {value=value,hint=hint}
    end
    local function build(c)
        local holder=c.Pages:GetParent();local outer=holder:GetOuter();local st=ui.style()
        local w=new("UserWidget",outer);local tree=new("WidgetTree",w);w.WidgetTree=tree
        local root=new("Border",tree);tree.RootWidget=root;root:SetBrushColor({R=0,G=0,B=0,A=0});root:SetPadding(pad(22,12,18,14))
        local body=new("VerticalBox",tree);root:SetContent(body)
        local cards=new("HorizontalBox",tree);col(body,cards,false,pad(0,0,0,18))
        S.buttons={};S.rows={};S.kpis={
            supply=kpi(cards,tree,tr("Supply","Podaż"),st.AccentBright,false,0xEA0B),
            served=kpi(cards,tree,tr("Served","Obsłużone"),st.Success,false,0xE6E1),
            unused=kpi(cards,tree,tr("Unused","Niewykorzystane"),st.Text,false,0xE850),
            model=kpi(cards,tree,tr("Model","Model"),st.AccentBright,true,0xE031),
        }
        local tabs=new("HorizontalBox",tree);col(body,tabs,false,pad(0,0,0,10))
        S.rackTab=appendAction(tabs,tree,tr("Racks","Racki"),function() selectMode("racks") end,nil,false,"tab",0xE1A1)
        S.groupTab=appendAction(tabs,tree,tr("Groups","Grupy"),function() selectMode("groups") end,nil,false,"tab",0xE1DB)
        local spacer=new("Spacer",tree);row(tabs,spacer,1)
        appendAction(tabs,tree,tr("Release all","Zwolnij wszystkie"),function()
            local n,failed=0,0
            for _,r in ipairs(api.racks()) do if r.assigned then local ok=api.setRack(r.address,false);if ok then n=n+1 else failed=failed+1 end end end
            notify(failed==0,(tr("Released %d, failed %d","Zwolniono %d, błędy %d")):format(n,failed))
        end,nil,false,nil,0xE5CD)
        S.notice=label(tree,"",st.BodySize or 17,st.TextSubtle,"Regular");col(body,S.notice,false,pad(0,0,0,8))
        local tableHead=card(tree,nil,nil,pad(12,10,12,10));local headerLine=new("HorizontalBox",tree);tableHead:SetContent(headerLine)
        S.head={};local sizes={2,1.3,1.2,1.35,1.1}
        for i=1,5 do local t=label(tree,"",st.SmallSize or 15,st.TextMuted,"SemiBold");row(headerLine,t,sizes[i],pad(3,0,3,0));S.head[i]=t end
        col(body,tableHead,false,pad(0,0,0,5))
        local scroll=new("ScrollBox",tree);col(body,scroll,true)
        S.table=scroll;S.tree=tree;S.page=w;S.holder=putPage(c,w);w:SetVisibility(0)
    end
    local function createTableRow()
        local st=ui.style();local tree=S.tree
        local box=card(tree,nil,nil,pad(12,8,12,8));local line=new("HorizontalBox",tree);box:SetContent(line)
        local item={box=box,columns={}}
        for i,weight in ipairs({2,1.3,1.2,1.35}) do
            local t=label(tree,"",st.BodySize or 17,i==1 and st.Text or st.TextSubtle,i==1 and "SemiBold" or "Regular")
            row(line,t,weight,pad(3,0,3,0));item.columns[i]=t
        end
        item.button=action(tree,"",function() if item.click then item.click() end end,false)
        row(line,item.button.box,1.1,pad(3,0,3,0));local slot=S.table:AddChild(box);if valid(slot) then try(function() slot:SetPadding(pad(0,2,0,2)) end) end
        S.rows[#S.rows+1]=item;return item
    end
    local function groupRows(rows)
        local map={};local out={}
        for _,r in ipairs(rows) do if r.group>0 then
            local v=map[r.group]
            if not v then v={id=r.group,count=0,assigned=0,rate=0};map[r.group]=v;out[#out+1]=v end
            v.count=v.count+1; if r.assigned then v.assigned=v.assigned+1 end
            if r.mode==3 then v.rate=v.rate+math.max(0,r.rate) end
        end end
        table.sort(out,function(a,b) return a.id<b.id end);return out
    end
    local function rackStatus(r)
        if r.assigned then return r.mode==3 and tr("AI Platform","Platforma AI") or tr("Switching","Przełączanie") end
        if r.idle then return r.rate>0 and tr("Available","Dostępny") or tr("Offline","Bez produkcji") end
        return ({[0]=tr("Projects","Projekty"),[1]=tr("Mining","Kopanie"),[2]=tr("Cloud","Chmura")})[r.mode] or tr("Busy","Zajęty")
    end
    refresh=function()
        if not S.active or not valid(S.page) then return end
        local v=api.stats();local count=0
        text(S.kpis.supply.value,("%.1f tok/s"):format(v.supply or 0))
        text(S.kpis.served.value,("%.1f tok/s"):format(v.served or 0))
        text(S.kpis.served.hint,("$%.0f/min"):format(v.revenue or 0))
        text(S.kpis.unused.value,("%.1f tok/s"):format(math.max(0,(v.supply or 0)-(v.served or 0))))
        text(S.kpis.model.value,(v.model and #v.model>0) and v.model or "—")
        text(S.kpis.model.hint,v.selectedModel==nil and tr("Status unknown","Status nieznany")
            or v.selectedModel==-1 and tr("Best automatically","Najlepszy automatycznie")
            or tr("Selected manually","Wybrany ręcznie"))
        local header=S.mode=="groups" and {tr("Group","Grupa"),tr("Racks","Racki"),tr("Output","Produkcja"),tr("Assigned","Przypisane"),tr("AI Platform","Platforma AI")} or {tr("Rack","Rack"),tr("Group","Grupa"),tr("Output","Produkcja"),tr("Workload","Tryb"),tr("AI Platform","Platforma AI")}
        for i,t in ipairs(header) do text(S.head[i],t) end
        local rows=v.ready and api.racks() or {}
        for _,r in ipairs(rows) do if r.assigned then count=count+1 end end
        text(S.kpis.supply.hint,(tr("%d assigned racks","%d przypisanych racków")):format(count))
        text(S.notice,v.ready and tr("Assign idle racks or groups to the platform.","Przypisz wolne racki lub grupy do platformy.") or (v.error or tr("Routing inactive","Przekazywanie nieaktywne")))
        if S.mode=="groups" then rows=groupRows(rows) end
        for i,r in ipairs(rows) do
            local view=S.rows[i] or createTableRow();view.box:SetVisibility(0)
            local data,button,click
            if S.mode=="groups" then
                data={api.groupName(r.id),r.count,("%.1f tok/s"):format(r.rate),("%d / %d"):format(r.assigned,r.count)}
                local on=r.assigned==0;button=on and tr("Assign","Przypisz") or tr("Release","Zwolnij")
                    click=function() local n,skipped=api.setGroup(r.id,on);notify(n>0,(tr("Changed %d; skipped %d","Zmieniono %d; pominięto %d")):format(n,skipped)) end
            else
                data={r.name,api.groupName(r.group),("%.1f tok/s"):format(r.rate),rackStatus(r)}
                button=r.assigned and tr("Release","Zwolnij") or (r.idle and tr("Assign","Przypisz") or "—")
                if r.assigned or r.canAssign then click=function() local ok,msg=api.setRack(r.address,not r.assigned);notify(ok,msg) end end
            end
            for c,value in ipairs(data) do text(view.columns[c],value) end
            text(view.button.label,button);view.click=click;view.button.box:SetVisibility(click and 0 or 3)
        end
        for i=#rows+1,#S.rows do S.rows[i].box:SetVisibility(1);S.rows[i].click=nil end
        S.rackTab.selected=S.mode=="racks";S.groupTab.selected=S.mode=="groups"
        S.lastRefresh=os.clock()
    end

    release=function(moved)
        if not S.active then return true end
        local c=S.console;local saved=S.saved
        S.active=false;remove(S.page);S.page=nil
        if S.tab then S.tab.button.selected=false;paint(S.tab.button,false) end
        if valid(c) and saved then
            local foreign=headerForeign(c)
            returnHeader(c)
            if not foreign then
                c.Pages:SetVisibility(saved.visibility)
                local changed=moved or id(try(function() return c:GetPage() end))~=id(saved.page)
                for _,entry in ipairs(saved.native) do
                    if valid(entry.widget) then
                        if entry.opacity~=nil then try(function() entry.widget.SelectedBar:SetRenderOpacity(entry.opacity) end) end
                        if entry.selected and not changed then try(function() entry.widget.Button:SetSelected(true) end) end
                    end
                end
            end
        end
        S.saved=nil;S.rows={};S.buttons={};return true
    end
    local function open()
        local c,opened=console();if not opened or not valid(c) then return false end
        if S.active then return true end
        if not navTab(c) then return false end
        if DCT.emit then DCT.emit("agent_ops:release",DCT.mod.id) end
        if DCT.release_agent_ops_others and not DCT.release_agent_ops_others() then return false end
        if headerForeign(c) then return false end
        local _,native=navigation(c);S.console=c
        local saved={page=try(function() return c:GetPage() end),visibility=c.Pages:GetVisibility(),native={}}
        for _,r in ipairs(native or {}) do
            local entry={widget=r,selected=try(function() return r.Button:IsSelected() end),opacity=try(function() return r.SelectedBar:GetRenderOpacity() end)}
            saved.native[#saved.native+1]=entry
        end
        S.saved=saved;S.mode="racks";S.active=true
        local ok,err=pcall(function()
            build(c);takeHeader(c)
            for _,r in ipairs(saved.native) do
                if r.selected then try(function() r.widget.Button:SetSelected(false) end) end
                if r.opacity~=nil then try(function() r.widget.SelectedBar:SetRenderOpacity(0) end) end
            end
            c.Pages:SetVisibility(1);S.tab.button.selected=true;paint(S.tab.button,true);refresh()
        end)
        if not ok then release(false);DCT.warn("AI Platform Agent Ops: %s",tostring(err));return false end
        return true
    end
    local clickPending=false
    DCT.key("LEFT_MOUSE_BUTTON",function() clickPending=true end)
    local function onClick(c)
        if S.tab and hover(S.tab.button.box) then if not S.active then open() end;return end
        if not S.active then return end
        local group,native=navigation(c)
        for _,n in ipairs(native or {}) do if hover(n) or hover(try(function() return n.Button end)) then release(false);return end end
        if valid(group) then
            for i=0,group:GetChildrenCount()-1 do
                local child=group:GetChildAt(i)
                if id(child)~=id(S.tab.root) and hover(child) then release(false);return end
            end
        end
        for _,b in ipairs(S.buttons or {}) do if b.run and hover(b.box) then b.run();return end end
        for _,r in ipairs(S.rows or {}) do if r.click and hover(r.button.box) then r.click();return end end
    end
    local lastError=nil
    DCT.every(150,function()
        local ok,err=pcall(function()
            local c,opened=console()
            if not opened or not valid(c) then if S.active then release(false) end;clickPending=false;return end
            if id(S.console)~=id(c) then if S.active then release(false) end;S.console=c;S.tab=nil end
            if not navTab(c) then return end
            if clickPending then clickPending=false;onClick(c) end
            if not S.active then paint(S.tab.button,hover(S.tab.button.box));return end
            if not valid(S.page) or not valid(S.page:GetParent()) or not keepHeader(c) or id(try(function() return c:GetPage() end))~=id(S.saved.page) then release(true);return end
            if c.Pages:GetVisibility()~=1 then c.Pages:SetVisibility(1) end
            for _,b in ipairs(S.buttons) do paint(b,b.selected or hover(b.box)) end
            for _,r in ipairs(S.rows) do paint(r.button,r.click and hover(r.button.box)) end
            if not S.lastRefresh or os.clock()-S.lastRefresh>=1 then refresh() end
        end)
        if not ok and tostring(err)~=lastError then lastError=tostring(err);DCT.warn("Agent Ops Manager: %s",lastError);pcall(release,false) end
    end)
    DCT.on("agent_ops:release",function(owner) if owner~=DCT.mod.id then release(false) end end)
    DCT.on("map_loaded",function() S={mode="racks",rows={},buttons={}};clickPending=false end)
    DCT.on("game_ready",function() if not valid(S.console) then S={mode="racks",rows={},buttons={}} end end)
    return {open=open,close=function() return release(false) end,release=function() return release(false) end}
end
