local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local TS=game:GetService("TweenService")
local player=Players.LocalPlayer
local parent=(gethui and gethui()) or player:WaitForChild("PlayerGui")
for _,n in ipairs({"VyrexWindow","XyroWindow"}) do local old=parent:FindFirstChild(n) if old then old:Destroy() end end
local env=(getgenv and getgenv()) or {}
local IconsV2=env.VyrexIcons
if not IconsV2 then pcall(function() IconsV2=loadstring(game:HttpGetAsync("https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua"))() if IconsV2.SetIconsType then IconsV2.SetIconsType("lucide") end env.VyrexIcons=IconsV2 end) end
local function lucideIcon(p,name,x,y,size,color)
 local img=Instance.new("ImageLabel") img.Position=UDim2.fromOffset(x,y) img.Size=UDim2.fromOffset(size,size)
 img.BackgroundTransparency=1 img.ImageColor3=color img.ZIndex=6
 pcall(function() local ic=IconsV2 and IconsV2.GetIcon and IconsV2.GetIcon(name) if type(ic)=="string" then img.Image=ic end end) img.Parent=p return img
end
local LOGO="rbxthumb://type=Asset&id=113827603342433&w=420&h=420"
local function hex(h) return Color3.fromHex(h) end
local BORDER,CARD,CARD2,LIGHT,GRAY,DIM,GREEN=hex("#2A2A2E"),hex("#161618"),hex("#1E1E20"),hex("#F5F5F8"),hex("#9E9EA6"),hex("#696971"),hex("#2DFF8C")
local BOLD=Enum.Font.MontserratBold
local SIDE=150
local PLAN="FREE" -- ganti jadi "PREMIUM" untuk versi premium
local DISCORD="https://discord.gg/pj23hdhga"
local function make(c,p,to) local o=Instance.new(c) for k,v in pairs(p) do o[k]=v end o.Parent=to return o end
local function round(o,r) make("UICorner",{CornerRadius=UDim.new(0,r)},o) end
local function stroke(o,c,t) return make("UIStroke",{Color=c or BORDER,Thickness=math.max(t or 1,1),ApplyStrokeMode=Enum.ApplyStrokeMode.Border},o) end
local activeTweens={}
local animationsEnabled=true
local function tween(o,t,p,style,dir)
 t=animationsEnabled and t or 0
 local list=activeTweens[o] or {} activeTweens[o]=list
 for i=#list,1,-1 do
  local record=list[i] local conflict=false
  for property in pairs(p) do if record.properties[property] then conflict=true break end end
  if conflict then table.remove(list,i) record.tween:Cancel() end -- hapus dulu, baru Cancel (Completed langsung terpanggil)
 end
 activeTweens[o]=list
 local tw=TS:Create(o,TweenInfo.new(t,style or Enum.EasingStyle.Quint,dir or Enum.EasingDirection.Out),p)
 local properties={} for property in pairs(p) do properties[property]=true end
 local record={tween=tw,properties=properties}
 table.insert(list,record)
 tw.Completed:Connect(function()
  local current=activeTweens[o] if not current then return end
  local index=table.find(current,record) if index then table.remove(current,index) end
  if #current==0 then activeTweens[o]=nil end
 end)
 tw:Play() return tw
end
local function stopTweens(o)
 local list=activeTweens[o] if not list then return end
 activeTweens[o]=nil
 for _,record in ipairs(list) do record.tween:Cancel() end
end
local function text(to,str,pos,size,fs,color,align) return make("TextLabel",{Text=str,Position=pos,Size=size,BackgroundTransparency=1,Font=BOLD,TextSize=fs,TextColor3=color or LIGHT,TextXAlignment=align or Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,ZIndex=6},to) end
local function box(to,x,y,w,h,color,r) local f=make("Frame",{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=color,BorderSizePixel=0},to) if r then round(f,r) end return f end
local function gradient(o,rot,stops) return make("UIGradient",{Rotation=rot,Color=ColorSequence.new(stops)},o) end
local function grad(o,rot) return gradient(o,rot or 120,{ColorSequenceKeypoint.new(0,hex("#FFFFFF")),ColorSequenceKeypoint.new(.45,hex("#B8B8C0")),ColorSequenceKeypoint.new(1,hex("#66666E"))}) end
local function fadeLine(parent,x,y,w,h,vertical)
 local f=box(parent,x,y,w,h,hex("#3A3A3E")) f.ZIndex=5
 make("UIGradient",{Rotation=vertical and 90 or 0,Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.15,.6),NumberSequenceKeypoint.new(.35,.25),NumberSequenceKeypoint.new(.5,.1),NumberSequenceKeypoint.new(.65,.25),NumberSequenceKeypoint.new(.85,.6),NumberSequenceKeypoint.new(1,1)})},f)
 return f
end

local gui=make("ScreenGui",{Name="XyroWindow",ResetOnSpawn=false,DisplayOrder=999,IgnoreGuiInset=true},parent)

local main=make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(660,392),BackgroundColor3=hex("#0B0B0D"),BorderSizePixel=0,ClipsDescendants=false},gui)
round(main,14) local mainStroke=stroke(main,hex("#4A4A52")) mainStroke.LineJoinMode=Enum.LineJoinMode.Round
make("UIGradient",{Rotation=90,Color=ColorSequence.new({ColorSequenceKeypoint.new(0,hex("#55555F")),ColorSequenceKeypoint.new(.5,hex("#2A2A2E")),ColorSequenceKeypoint.new(1,hex("#17171A"))})},mainStroke)
gradient(main,115,{ColorSequenceKeypoint.new(0,hex("#1D1D21")),ColorSequenceKeypoint.new(.35,hex("#0B0B0D")),ColorSequenceKeypoint.new(.7,hex("#040405")),ColorSequenceKeypoint.new(1,hex("#15151A"))})
local scale=make("UIScale",{},main)
local bottomLine=make("Frame",{AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-1),Size=UDim2.new(1,-180,0,2),BackgroundColor3=Color3.new(1,1,1),BackgroundTransparency=.55,BorderSizePixel=0,ZIndex=50},main) round(bottomLine,1)
gradient(bottomLine,0,{ColorSequenceKeypoint.new(0,Color3.new(1,1,1)),ColorSequenceKeypoint.new(.5,Color3.new(1,1,1)),ColorSequenceKeypoint.new(1,Color3.new(1,1,1))})
bottomLine:FindFirstChildOfClass("UIGradient").Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.25,.45),NumberSequenceKeypoint.new(.75,.45),NumberSequenceKeypoint.new(1,1)})
local shadow=make("ImageLabel",{AnchorPoint=Vector2.new(.5,.5),Size=UDim2.fromOffset(708,440),BackgroundTransparency=1,Image="rbxassetid://6014261993",ImageColor3=Color3.new(0,0,0),ImageTransparency=.4,ScaleType=Enum.ScaleType.Slice,SliceCenter=Rect.new(49,49,450,450),ZIndex=0},gui)
local shadowScale=make("UIScale",{},shadow)
local function syncShadow()
 shadow.Position=main.Position+UDim2.fromOffset(0,6)
 shadow.Visible=main.Visible
 shadowScale.Scale=scale.Scale
end
main:GetPropertyChangedSignal("Position"):Connect(syncShadow)
main:GetPropertyChangedSignal("Visible"):Connect(syncShadow)
scale:GetPropertyChangedSignal("Scale"):Connect(syncShadow)
syncShadow()
local maximized=false
local shown=true
local mainPos
local defaultSize=85
local userScale=defaultSize/100
local function baseScale()
 local cam=workspace.CurrentCamera local v=cam and cam.ViewportSize or Vector2.new(1280,720)
 return math.clamp(math.min(1,(v.X-70)/660,(v.Y-56)/392)*userScale,.35,userScale)
end
local function maxScale()
 local cam=workspace.CurrentCamera local v=cam and cam.ViewportSize or Vector2.new(1280,720)
 return math.max(.35,math.min(1.8,(v.X-16)/660,(v.Y-72)/392))
end
local base=baseScale() local defaultScale=base local camConn
local function hookCamera()
 if camConn then camConn:Disconnect() end
 local cam=workspace.CurrentCamera if not cam then return end
 camConn=cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
  defaultScale=baseScale()
  if not maximized then base=defaultScale
  else base=maxScale() end
  if main.Visible and shown then tween(scale,.25,{Scale=base}) end
 end)
end
hookCamera()
scale.Scale=base
local cameraChangedConn=workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera)

local headerBg=box(main,1,1,658,40,hex("#0E0E10"),15) gradient(headerBg,0,{ColorSequenceKeypoint.new(0,hex("#1A1A1F")),ColorSequenceKeypoint.new(.5,hex("#0A0A0C")),ColorSequenceKeypoint.new(1,hex("#17171C"))})

-- BACKGROUND dari link (butuh writefile + getcustomasset)
local BG_URL="https://raw.githubusercontent.com/XyroLab/XyroScript/refs/heads/main/Meta_AI_vyrex_anime_20261229_015807.png"
do
 local getAsset=getcustomasset or getsynasset
 if getAsset and writefile then
  local bg=make("ImageLabel",{Name="Background",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,ImageTransparency=.3,ScaleType=Enum.ScaleType.Crop,ZIndex=1},main)
  round(bg,14)
  task.spawn(function()
   local ok,err=pcall(function()
    local data=game:HttpGet(BG_URL)
    assert(data:sub(2,4)=="PNG","link bukan file PNG")
    writefile("xyro_bg.png",data)
    bg.Image=getAsset("xyro_bg.png")
    headerBg.BackgroundTransparency=.5
   end)
   if not ok then warn("BG gagal: "..tostring(err)) end
  end)
 else
  warn("BG: executor tidak support getcustomasset/writefile")
 end
end

local top=make("Frame",{Size=UDim2.new(1,0,0,40),BackgroundTransparency=1,Active=true,ZIndex=5},main)
local logoBg=box(top,10,5,30,30,CARD,9)
local logo=make("ImageLabel",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Image=LOGO,ScaleType=Enum.ScaleType.Crop,ZIndex=6},logoBg) round(logo,9)
local titleLabel=text(top,"XYRO | "..PLAN,UDim2.fromOffset(48,4),UDim2.fromOffset(170,18),14)
local subLabel=text(top,"Use the script wisely.",UDim2.fromOffset(48,22),UDim2.fromOffset(150,13),10,GRAY) subLabel.Font=Enum.Font.GothamMedium
local logoLetter=text(logoBg,"X",UDim2.fromScale(0,0),UDim2.fromScale(1,1),16,GREEN,Enum.TextXAlignment.Center) logoLetter.ZIndex=7 logoLetter.Visible=false
fadeLine(top,SIDE,11,1,18,true)

-- nama game + link Discord (tengah atas)
local info=make("Frame",{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,3),Size=UDim2.fromOffset(190,35),BackgroundTransparency=1,ZIndex=6},top)
local gameText=text(info,"Loading...",UDim2.fromOffset(0,0),UDim2.new(1,0,0,19),13,LIGHT,Enum.TextXAlignment.Center)
gameText.TextTruncate=Enum.TextTruncate.AtEnd
task.spawn(function() local ok,data=pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end) gameText.Text=ok and data.Name or "Unknown Game" end)
local dcBtn=make("TextButton",{Text=DISCORD,Position=UDim2.fromOffset(0,19),Size=UDim2.new(1,0,0,15),BackgroundTransparency=1,Font=BOLD,TextSize=10,TextColor3=GRAY,TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=6},info)
dcBtn.Activated:Connect(function()
 local copy=setclipboard or toclipboard
 local ok=copy and pcall(copy,DISCORD)
 dcBtn.Text=ok and "Tersalin!" or "Gagal menyalin"
 task.delay(1.5,function() dcBtn.Text=DISCORD end)
end)

local function topBtn(x) local b=make("TextButton",{Text="",Position=UDim2.new(1,x,0,5),Size=UDim2.fromOffset(30,30),BackgroundColor3=CARD2,BackgroundTransparency=1,AutoButtonColor=false,BorderSizePixel=0,ZIndex=6},top) round(b,8) return b end
local minBtn=topBtn(-66) lucideIcon(minBtn,"minus",7,7,16,GRAY)
local closeBtn=topBtn(-34) lucideIcon(closeBtn,"x",7,7,16,GRAY)
local function pressFx(btn,hover)
 btn.MouseEnter:Connect(function() tween(btn,.2,{BackgroundColor3=hover or CARD2,BackgroundTransparency=0}) end)
 btn.MouseLeave:Connect(function() tween(btn,.25,{BackgroundTransparency=1}) end)
 btn.MouseButton1Down:Connect(function() tween(btn,.12,{BackgroundColor3=hover or CARD2,BackgroundTransparency=0}) end)
 btn.MouseButton1Up:Connect(function() tween(btn,.25,{BackgroundTransparency=1}) end)
end
pressFx(minBtn) pressFx(closeBtn,hex("#BE2D37"))

fadeLine(main,14,40,632,1,false)
local vLine=fadeLine(main,SIDE,40,1,340,true)

local content=make("Frame",{Position=UDim2.fromOffset(SIDE+1,41),Size=UDim2.new(1,-SIDE-1,1,-88),BackgroundTransparency=1,ClipsDescendants=true},main)

local sections={}
local features={}
local sideScroll=make("ScrollingFrame",{Position=UDim2.fromOffset(0,44),Size=UDim2.fromOffset(SIDE,256),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=hex('#3A3A42'),CanvasSize=UDim2.new(),ZIndex=5},main)
local function layoutSections(anim)
 local y=6
 for _,sec in ipairs(sections) do
  if anim then tween(sec.head,.35,{Position=UDim2.fromOffset(10,y)}) else sec.head.Position=UDim2.fromOffset(10,y) end
  for i,sb in ipairs(sec.subs) do
   local targetPos=sec.open and UDim2.fromOffset(26,y+i*28) or UDim2.fromOffset(26,y+32)
   local targetSize=UDim2.fromOffset(SIDE-36,sec.open and 26 or 0)
   if anim then
    tween(sb.btn,.35,{Position=targetPos,Size=targetSize})
    tween(sb.icon,.25,{ImageTransparency=sec.open and 0 or 1})
    tween(sb.tx,.25,{TextTransparency=sec.open and 0 or 1})
   else
    sb.btn.Position=targetPos sb.btn.Size=targetSize
    sb.icon.ImageTransparency=sec.open and 0 or 1
    sb.tx.TextTransparency=sec.open and 0 or 1
   end
  end
  if sec.line then
   local lh=sec.open and (#sec.subs*28-2) or 0
   if sec.open then sec.line.Visible=true end
   if anim then tween(sec.line,.35,{Position=UDim2.fromOffset(17,y+34),Size=UDim2.fromOffset(1,lh)}) else sec.line.Position=UDim2.fromOffset(17,y+34) sec.line.Size=UDim2.fromOffset(1,lh) sec.line.Visible=sec.open end
   if anim and not sec.open then
    local gen=sec.gen
    task.delay(.36,function() if sec.gen==gen and not sec.open then sec.line.Visible=false end end)
   end
  end
  y=y+32+(sec.open and #sec.subs*28 or 0)
 end
 sideScroll.CanvasSize=UDim2.fromOffset(0,y+4)
end
local function setSection(sec,open)
 if sec.open==open then return end
 sec.open=open sec.gen=(sec.gen or 0)+1
 local gen=sec.gen
 tween(sec.chev,.35,{Rotation=open and 180 or 0},Enum.EasingStyle.Sine,Enum.EasingDirection.InOut)
 if open then
  for _,sb in ipairs(sec.subs) do
   sb.btn.Visible=true
   sb.btn.Size=UDim2.fromOffset(SIDE-36,0)
   sb.icon.ImageTransparency=1
   sb.tx.TextTransparency=1
  end
 else
  for _,sb in ipairs(sec.subs) do sb.btn.Visible=true end
 end
 layoutSections(true)
 if not open then
  task.delay(.36,function()
   if sec.gen==gen and not sec.open then
    for _,sb in ipairs(sec.subs) do sb.btn.Visible=false end
   end
  end)
 end
end
local pageTitle=text(content,"",UDim2.fromOffset(18,14),UDim2.fromOffset(200,22),16) pageTitle.ZIndex=20
local pages={}
local currentPage=nil
local indicator=box(sideScroll,18,0,6,6,Color3.new(1,1,1),3)
indicator.ZIndex=12 indicator.Visible=false
local activeBtn
local function moveIndicator(anim)
 if not activeBtn then return end
 indicator.Visible=activeBtn.Visible
 local pos=UDim2.fromOffset(26+(SIDE-36)-16,activeBtn.Position.Y.Offset+12)
 if anim then tween(indicator,.3,{Position=pos}) else indicator.Position=pos end
end
local function openPage(nm)
 for _,sec in ipairs(sections) do for _,sb in ipairs(sec.subs) do if sb.name==nm then setSection(sec,true) end end end
 if currentPage==nm then return end currentPage=nm
 for _,sec in ipairs(sections) do for _,sb in ipairs(sec.subs) do
  local on=sb.name==nm
  sb.btn:SetAttribute('active',on)
  sb.btn.BackgroundColor3=on and hex("#26262C") or CARD2 sb.btn.BackgroundTransparency=on and 0 or 1
 end end
 for _,sec in ipairs(sections) do for _,sb in ipairs(sec.subs) do
  if sb.name==nm then activeBtn=sb.btn end
 end end
 moveIndicator(indicator.Visible)
 local pg=pages[nm] if not pg then return end
 for k,o in pairs(pages) do if k~=nm then o.Visible=false o.GroupTransparency=1 end end
 currentPage=nm
 pg.Visible=true pg.GroupTransparency=1 pg.Position=UDim2.fromOffset(10,20)
 tween(pg,.45,{Position=UDim2.fromOffset(10,6),GroupTransparency=0})
 pageTitle.Visible=false pageTitle.Text=nm pageTitle.Position=UDim2.fromOffset(18,22) pageTitle.TextTransparency=1
 tween(pageTitle,.4,{Position=UDim2.fromOffset(18,14),TextTransparency=0})
end
-- halaman + tombol sidebar, dipakai Elements.lua
local categoryMap={}
local function createSidebarSection(name)
 name=tostring(name or "Menu")
 local key=string.lower(name)
 if categoryMap[key] then return categoryMap[key] end
 local head=make("TextButton",{Text="",Position=UDim2.fromOffset(10,6),Size=UDim2.fromOffset(SIDE-20,32),BackgroundColor3=CARD2,BackgroundTransparency=1,AutoButtonColor=false,BorderSizePixel=0,ZIndex=6},sideScroll)
 round(head,8)
 local lb=text(head,name,UDim2.fromOffset(12,0),UDim2.new(1,-48,1,0),12)
 local chev=lucideIcon(head,"chevron-down",SIDE-44,9,14,DIM) chev.Rotation=180
 local sec={head=head,label=lb,chev=chev,subs={},open=true,name=name,gen=0}
 categoryMap[key]=sec
 sections[#sections+1]=sec
 head.MouseEnter:Connect(function() tween(head,.2,{BackgroundTransparency=0}) end)
 head.MouseLeave:Connect(function() tween(head,.25,{BackgroundTransparency=1}) end)
 head.Activated:Connect(function() setSection(sec,not sec.open) end)
 layoutSections(false)
 return sec
end
local function addPage(nm,iconName,categoryName)
 nm=tostring(nm or "Page")
 if pages[nm] then return pages[nm] end
 local sec=createSidebarSection(categoryName or "Menu")
 local sub=make("TextButton",{Text="",Position=UDim2.fromOffset(26,52),Size=UDim2.fromOffset(SIDE-36,26),BackgroundColor3=CARD2,BackgroundTransparency=1,AutoButtonColor=false,BorderSizePixel=0,ZIndex=9,Visible=sec.open},sideScroll)
 round(sub,8)
 local ic=lucideIcon(sub,iconName or "circle",8,5,15,GRAY)
 local tx=text(sub,nm,UDim2.fromOffset(30,0),UDim2.fromOffset(80,26),12) tx.ZIndex=10 ic.ZIndex=10
 sub.MouseEnter:Connect(function() if not sub:GetAttribute('active') then tween(sub,.2,{BackgroundColor3=CARD2,BackgroundTransparency=0}) end tween(ic,.2,{ImageColor3=LIGHT}) end)
 sub.MouseLeave:Connect(function() if not sub:GetAttribute('active') then tween(sub,.25,{BackgroundTransparency=1}) end tween(ic,.25,{ImageColor3=GRAY}) end)
 sec.subs[#sec.subs+1]={btn=sub,icon=ic,tx=tx,name=nm}
 local function follow() if activeBtn==sub then moveIndicator(false) end end
 sub:GetPropertyChangedSignal("Position"):Connect(follow)
 sub:GetPropertyChangedSignal("Visible"):Connect(follow)
 sub.Activated:Connect(function() openPage(nm) end)
 pages[nm]=make("CanvasGroup",{GroupTransparency=0,Position=UDim2.fromOffset(10,6),Size=UDim2.new(1,-20,1,-12),BackgroundColor3=hex("#141418"),BackgroundTransparency=1,BorderSizePixel=0,Visible=false,ZIndex=10},content)
 layoutSections(false)
 if not currentPage then openPage(nm) end
 return pages[nm]
end


fadeLine(main,14,346,632,1,false)
local verPill=box(main,0,0,44,18,hex("#0E2E1B"),9) verPill.AnchorPoint=Vector2.new(.5,0) verPill.Position=UDim2.new(.5,0,1,-32) verPill.ZIndex=22 stroke(verPill,GREEN,1)
local verTx=text(verPill,"V1.0.0",UDim2.fromOffset(0,0),UDim2.fromScale(1,1),10,GREEN,Enum.TextXAlignment.Center) verTx.ZIndex=23
-- jam sekarang (pojok kanan bawah)
local clockPill=box(main,0,0,66,20,hex("#101013"),10) clockPill.AnchorPoint=Vector2.new(1,0) clockPill.Position=UDim2.new(1,-24,1,-33) stroke(clockPill,hex("#3A3A3E"),1)
lucideIcon(clockPill,"clock",8,4,12,GRAY)
local clockText=text(clockPill,os.date("%H:%M"),UDim2.fromOffset(25,0),UDim2.fromOffset(34,20),11,GRAY)
task.spawn(function() while gui.Parent do clockText.Text=os.date("%H:%M") task.wait(1) end end)
local avatar=make("ImageLabel",{Position=UDim2.fromOffset(12,353),Size=UDim2.fromOffset(30,30),BackgroundColor3=CARD,Image="rbxthumb://type=AvatarHeadShot&id="..player.UserId.."&w=150&h=150",ZIndex=6},main)
round(avatar,14) stroke(avatar)
local dotOnline=box(main,33,375,9,9,GREEN,5) dotOnline.ZIndex=7 stroke(dotOnline,hex("#050506"),2)
local nameText=text(main,player.DisplayName,UDim2.fromOffset(49,352),UDim2.fromOffset(95,15),12) nameText.TextTruncate=Enum.TextTruncate.AtEnd
local userText=text(main,PLAN,UDim2.fromOffset(49,368),UDim2.fromOffset(95,13),11,DIM) userText.TextTruncate=Enum.TextTruncate.AtEnd

-- SEARCH: tertutup = ikon saja, ditekan = terbuka
local searchBg=make("Frame",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-68,0,5),Size=UDim2.fromOffset(30,30),BackgroundColor3=hex("#0B0B0D"),BackgroundTransparency=1,BorderSizePixel=0,ClipsDescendants=true,ZIndex=8},top)
round(searchBg,8)
local searchBtn=make("TextButton",{Text="",Size=UDim2.fromOffset(30,30),BackgroundTransparency=1,ZIndex=10},searchBg)
local searchIcon=lucideIcon(searchBtn,"search",15,15,16,GRAY) searchIcon.AnchorPoint=Vector2.new(.5,.5) searchIcon.ZIndex=11
local iconScale=make("UIScale",{},searchIcon)
local searchStroke=stroke(searchBg,hex("#2A2A2E")) searchStroke.Transparency=1
local searchBox=make("TextBox",{Position=UDim2.fromOffset(25,0),Size=UDim2.new(1,-29,1,0),BackgroundTransparency=1,Font=Enum.Font.GothamMedium,TextSize=10,TextColor3=LIGHT,PlaceholderText="Search...",PlaceholderColor3=DIM,Text="",ClearTextOnFocus=false,TextXAlignment=Enum.TextXAlignment.Left,Visible=false,TextTransparency=1,ZIndex=9},searchBg)
local results=make("ScrollingFrame",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-68,0,42),Size=UDim2.fromOffset(150,0),BackgroundColor3=hex("#0B0B0D"),BorderSizePixel=0,ScrollBarThickness=2,CanvasSize=UDim2.new(),Visible=false,ZIndex=40},main)
round(results,8) stroke(results)
local searchOpen=false
local searchGen,resultGen=0,0
local function showResults(height)
 resultGen=resultGen+1 local g=resultGen
 if height>0 then
  if not results.Visible then results.Size=UDim2.fromOffset(150,0) results.Position=UDim2.new(1,-68,0,34) results.BackgroundTransparency=1 end
  results.Visible=true
  tween(results,.3,{Size=UDim2.fromOffset(150,height),Position=UDim2.new(1,-68,0,42),BackgroundTransparency=0},Enum.EasingStyle.Back)
 elseif results.Visible then
  tween(results,.2,{Size=UDim2.fromOffset(150,0),Position=UDim2.new(1,-68,0,34),BackgroundTransparency=1},Enum.EasingStyle.Quad,Enum.EasingDirection.In)
  task.delay(.21,function() if g==resultGen then results.Visible=false end end)
 end
end
local function renderResults()
 if not searchOpen then return end
 for _,o in ipairs(results:GetChildren()) do if o:IsA("TextButton") then o:Destroy() end end
 local q=string.lower(searchBox.Text)
 local n=0
 local function add(label,page)
  if q=="" or not string.find(string.lower(label),q,1,true) then return end
  local row=make("TextButton",{Text=label,Position=UDim2.fromOffset(4,4+n*28),Size=UDim2.new(1,-8,0,26),BackgroundColor3=CARD,Font=Enum.Font.GothamMedium,TextSize=10,TextColor3=LIGHT,TextTruncate=Enum.TextTruncate.AtEnd,BorderSizePixel=0,ZIndex=41},results)
  round(row,6)
  -- baris muncul bergantian
  row.BackgroundTransparency=1 row.TextTransparency=1
  local delayTime=n*.04
  task.delay(delayTime,function() if row.Parent then tween(row,.25,{BackgroundTransparency=0,TextTransparency=0}) end end)
  n=n+1
  row.Activated:Connect(function() openPage(page) searchBox.Text="" searchBox:ReleaseFocus() end)
 end
 for _,sec in ipairs(sections) do for _,sb in ipairs(sec.subs) do add(sb.name,sb.name) end end
 for _,f in ipairs(features) do add(f[1],f[3]) end
 showResults(n>0 and math.min(n*28+6,146) or 0)
 results.CanvasSize=UDim2.fromOffset(0,n*28+6)
end
local function setSearch(open)
 if open==searchOpen then return end
 searchOpen=open searchGen=searchGen+1 local g=searchGen
 -- jendela kecil: sembunyikan nama game supaya tidak tertimpa
 local hideInfo=open and main.Size.X.Offset<620
 if hideInfo then
  tween(gameText,.15,{TextTransparency=1}) tween(dcBtn,.15,{TextTransparency=1})
  task.delay(.16,function() if g==searchGen then info.Visible=false end end)
 else
  info.Visible=true
  tween(gameText,.3,{TextTransparency=0}) tween(dcBtn,.3,{TextTransparency=0})
 end
 -- ikon memantul dan berputar
 iconScale.Scale=.6
 tween(iconScale,.4,{Scale=1},Enum.EasingStyle.Back)
 searchIcon.Rotation=open and -90 or 90
 tween(searchIcon,.4,{Rotation=0,ImageColor3=open and LIGHT or GRAY},Enum.EasingStyle.Back)
 if open then
  searchBox.Visible=true
  tween(searchBg,.45,{Size=UDim2.fromOffset(125,24),Position=UDim2.new(1,-70,0,8),BackgroundTransparency=0},Enum.EasingStyle.Back)
  tween(searchIcon,.45,{Position=UDim2.fromOffset(13,12),Size=UDim2.fromOffset(12,12)},Enum.EasingStyle.Back)
  tween(searchStroke,.35,{Transparency=0})
  tween(searchBox,.35,{TextTransparency=0})
  task.delay(.1,function() if g==searchGen then searchBox:CaptureFocus() end end)
 else
  searchBox:ReleaseFocus()
  showResults(0)
  tween(searchBox,.15,{TextTransparency=1})
  tween(searchStroke,.25,{Transparency=1})
  tween(searchBg,.35,{Size=UDim2.fromOffset(30,30),Position=UDim2.new(1,-68,0,5),BackgroundTransparency=1},Enum.EasingStyle.Quint,Enum.EasingDirection.InOut)
  tween(searchIcon,.35,{Position=UDim2.fromOffset(15,15),Size=UDim2.fromOffset(16,16)})
  task.delay(.36,function() if g==searchGen then searchBox.Text="" searchBox.Visible=false end end)
 end
end
searchBtn.Activated:Connect(function() setSearch(not searchOpen) end)
searchBox:GetPropertyChangedSignal("Text"):Connect(renderResults)
searchBox.FocusLost:Connect(function() if searchBox.Text=="" then task.delay(.15,function() if searchBox.Text=="" and not searchBox:IsFocused() then setSearch(false) end end) end end)
local searchConn=UIS.InputBegan:Connect(function(input)
 if not searchOpen then return end
 if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
 local q=input.Position
 local function inside(o) local a,z=o.AbsolutePosition,o.AbsoluteSize return q.X>=a.X and q.X<=a.X+z.X and q.Y>=a.Y and q.Y<=a.Y+z.Y end
 if not inside(searchBg) and not (results.Visible and inside(results)) then setSearch(false) end
end)
gui.Destroying:Connect(function() searchConn:Disconnect() end)
minBtn.Activated:Connect(function() setSearch(false) end)
closeBtn.Activated:Connect(function() setSearch(false) end)

local openBtn=make("ImageButton",{ZIndex=200,Position=UDim2.new(0,19,.506,0),Size=UDim2.fromOffset(58,58),BackgroundColor3=hex("#0A0A0C"),AutoButtonColor=false,Image=LOGO,ScaleType=Enum.ScaleType.Crop},gui)
round(openBtn,14) local obStroke=stroke(openBtn) obStroke.LineJoinMode=Enum.LineJoinMode.Round
local openScale=make("UIScale",{Scale=1},openBtn)
mainPos=main.Position
local Lighting=game:GetService("Lighting")
local oldBlur=Lighting:FindFirstChild("VyrexBlur") if oldBlur then oldBlur:Destroy() end
local blur=make("BlurEffect",{Name="VyrexBlur",Size=0,Enabled=false},Lighting)
gui.Destroying:Connect(function() if blur then blur:Destroy() end end)
local function setBlur(on)
 blur.Enabled=true
 local tw=tween(blur,on and .45 or .3,{Size=on and 14 or 0})
 if not on then tw.Completed:Connect(function(st) if st==Enum.PlaybackState.Completed and blur.Size==0 then blur.Enabled=false end end) end
end
local showGen=0
local function show(vis)
 shown=vis
 showGen=showGen+1 local g=showGen setBlur(vis)
 if vis then
  main.Visible=true scale.Scale=base*.96
  main.Position=UDim2.new(mainPos.X.Scale,mainPos.X.Offset,mainPos.Y.Scale,mainPos.Y.Offset+44)
  tween(scale,.55,{Scale=base})
  tween(main,.55,{Position=mainPos})
 else
  local tw=tween(scale,.35,{Scale=base*.96},Enum.EasingStyle.Quint,Enum.EasingDirection.In)
  tween(main,.35,{Position=UDim2.new(mainPos.X.Scale,mainPos.X.Offset,mainPos.Y.Scale,mainPos.Y.Offset+44)},Enum.EasingStyle.Quint,Enum.EasingDirection.In)
  tw.Completed:Connect(function(st) if st==Enum.PlaybackState.Completed and g==showGen then main.Visible=false main.Position=mainPos end end)
  return tw
 end
end
setBlur(true)
local function minimize()
 if shown then show(false) end
end
minBtn.Activated:Connect(minimize)
-- mouse: InputChanged memakai objek MouseMovement, bukan objek MouseButton1 yang sama
local function sameDrag(began,input) return input==began or (began.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseMovement) end
local opening=false
local obDrag,obMoved,obStart,obPos,obInput=false,false
local obChanged,obEnded
openBtn.InputBegan:Connect(function(input)
 if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
 obDrag=true obMoved=false obStart=input.Position obInput=input local vp0=workspace.CurrentCamera.ViewportSize obPos=Vector2.new(vp0.X*openBtn.Position.X.Scale+openBtn.Position.X.Offset,vp0.Y*openBtn.Position.Y.Scale+openBtn.Position.Y.Offset)
end)
obChanged=UIS.InputChanged:Connect(function(input)
 if not obDrag or not obInput or not sameDrag(obInput,input) then return end
 if input.UserInputType~=Enum.UserInputType.MouseMovement and input.UserInputType~=Enum.UserInputType.Touch then return end
 local d=input.Position-obStart
 if d.Magnitude>7 then obMoved=true end
 if not obMoved then return end
 local vp=gui.AbsoluteSize
 local x=math.clamp(obPos.X+d.X,4,vp.X-62) local y=math.clamp(obPos.Y+d.Y,4,vp.Y-62)
 openBtn.Position=UDim2.fromOffset(x,y)
end)
obEnded=UIS.InputEnded:Connect(function(input)
 if input==obInput then
  obInput=nil if obDrag then task.delay(.05,function() obDrag=false end) end
 end
end)
gui.Destroying:Connect(function() if obChanged then obChanged:Disconnect() end if obEnded then obEnded:Disconnect() end end)
local function connect(signal,fn)
	local c=signal:Connect(fn)
	gui.Destroying:Connect(function() c:Disconnect() end)
	return c
end
local function isPress(i) return i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch end
-- floating button: buka / tutup UI, tombolnya tetap ada
openBtn.Activated:Connect(function()
 if obMoved then obMoved=false return end
 openScale.Scale=.82
 tween(openScale,.35,{Scale=1},Enum.EasingStyle.Back)
 setSearch(false)
 if shown then show(false) else show(true) end
end)

-- FPS dan ping (bisa digeser)
do
 local RunService=game:GetService("RunService")
 local Stats=game:GetService("Stats")
 local pill=make("TextButton",{Text="",AutoButtonColor=false,AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.075,0,.175,0),Size=UDim2.fromOffset(116,23),BackgroundColor3=hex("#0C0C0E"),BorderSizePixel=0,ZIndex=200},gui)
 round(pill,7)
 -- garis luar: terang di atas, gelap di samping dan bawah
 local rim=stroke(pill,Color3.new(1,1,1),1.2)
 gradient(rim,90,{ColorSequenceKeypoint.new(0,hex("#D5DAE3")),ColorSequenceKeypoint.new(.18,hex("#55565E")),ColorSequenceKeypoint.new(.5,hex("#222226")),ColorSequenceKeypoint.new(1,hex("#303036"))})
 lucideIcon(pill,"gauge",9,6,11,GRAY)
 local fpsText=text(pill,"--",UDim2.fromOffset(24,0),UDim2.fromOffset(22,23),10,GREEN)
 box(pill,49,6,1,11,hex("#3A3A3E"))
 lucideIcon(pill,"wifi",55,6,11,GRAY)
 local pingText=text(pill,"-- ms",UDim2.fromOffset(71,0),UDim2.fromOffset(42,23),10,GREEN)
 for _,o in ipairs(pill:GetDescendants()) do if o:IsA("GuiObject") then o.ZIndex=201 end end
 local input0,start,startPos
 connect(pill.InputBegan,function(i)
  if isPress(i) then input0,start,startPos=i,i.Position,pill.Position end
 end)
 connect(UIS.InputChanged,function(i)
  if not input0 then return end
  if i~=input0 and not (input0.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement) then return end
  local d,v=i.Position-start,gui.AbsoluteSize
  local x=v.X*startPos.X.Scale+startPos.X.Offset+d.X
  local y=v.Y*startPos.Y.Scale+startPos.Y.Offset+d.Y
  pill.Position=UDim2.fromOffset(math.clamp(x,58,math.max(58,v.X-58)),math.clamp(y,0,math.max(0,v.Y-23)))
 end)
 connect(UIS.InputEnded,function(i) if i==input0 then input0=nil end end)
 local frames,last=0,os.clock()
 connect(RunService.RenderStepped,function()
  frames=frames+1
  local now=os.clock()
  if now-last<.5 then return end
  fpsText.Text=tostring(math.floor(frames/(now-last)+.5))
  local ok,ping=pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
  pingText.Text=ok and math.floor(ping+.5).." ms" or "-- ms"
  frames,last=0,now
 end)
end

local popupOpen=false
local function popup(opts)
	if popupOpen then return end
	popupOpen=true
	local dim=make("TextButton",{Text="",AutoButtonColor=false,Size=UDim2.fromScale(1,1),BackgroundColor3=hex("#050507"),BackgroundTransparency=1,BorderSizePixel=0,Active=true,ZIndex=50},main)
	round(dim,14)
	tween(dim,.25,{BackgroundTransparency=.45})
	local glow=make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.56),Size=UDim2.fromOffset(316,212),BackgroundColor3=hex("#E5484D"),BackgroundTransparency=.92,BorderSizePixel=0,ZIndex=50},dim) round(glow,24)
	local card=make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.56),Size=UDim2.fromOffset(300,196),BackgroundColor3=hex("#141418"),BackgroundTransparency=.04,BorderSizePixel=0,ZIndex=51},dim)
	round(card,14)
	tween(glow,.32,{Position=UDim2.fromScale(.5,.5)},Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
	local cs=stroke(card,hex("#3A3A44"),1) cs.Transparency=.35
	local grad2=make("UIGradient",{Color=ColorSequence.new({ColorSequenceKeypoint.new(0,hex("#2A2A32")),ColorSequenceKeypoint.new(1,hex("#101014"))}),Rotation=90},card)
	local sc=make("UIScale",{Scale=.88},card)
	tween(card,.32,{Position=UDim2.fromScale(.5,.5)},Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
	tween(sc,.32,{Scale=1},Enum.EasingStyle.Back,Enum.EasingDirection.Out)
	local ring=box(card,126,18,48,48,hex("#2A1216"),24) ring.ZIndex=52
	local ringStroke=stroke(ring,hex("#E5484D"),1) ringStroke.Transparency=.45
	local picon=lucideIcon(card,"power",138,30,24,hex("#FF6B70")) picon.ZIndex=53
	local ttl=text(card,opts.title or "",UDim2.fromOffset(24,76),UDim2.fromOffset(252,24),16,LIGHT) ttl.ZIndex=53 ttl.TextXAlignment=Enum.TextXAlignment.Center
	local body=text(card,opts.content or "",UDim2.fromOffset(32,100),UDim2.fromOffset(236,32),12,DIM) body.ZIndex=53
	body.TextWrapped=true body.TextYAlignment=Enum.TextYAlignment.Top body.TextXAlignment=Enum.TextXAlignment.Center body.Font=Enum.Font.GothamMedium
	task.spawn(function() while dim.Parent do tween(ring,.7,{BackgroundTransparency=.35}) task.wait(.75) if not dim.Parent then break end tween(ring,.7,{BackgroundTransparency=0}) task.wait(.75) end end)
	local function closePopup()
		popupOpen=false
		tween(dim,.2,{BackgroundTransparency=1})
		tween(card,.24,{Position=UDim2.fromScale(.5,.56)},Enum.EasingStyle.Quint,Enum.EasingDirection.In)
		tween(glow,.24,{Position=UDim2.fromScale(.5,.56)},Enum.EasingStyle.Quint,Enum.EasingDirection.In)
		tween(sc,.24,{Scale=.9},Enum.EasingStyle.Quint,Enum.EasingDirection.In)
		task.delay(.26,function() dim:Destroy() end)
	end
	local options=opts.options or {{text="OK"}}
	local bw=math.floor((300-40-(#options-1)*10)/#options)
	for i,opt in ipairs(options) do
		local danger=opt.style=="danger"
		local b=make("TextButton",{Text=opt.text or "OK",Position=UDim2.fromOffset(20+(i-1)*(bw+10),196-54),Size=UDim2.fromOffset(bw,38),BackgroundColor3=danger and hex("#E5484D") or hex("#23232B"),BackgroundTransparency=danger and 0 or .15,TextColor3=LIGHT,Font=BOLD,TextSize=13,AutoButtonColor=false,BorderSizePixel=0,ZIndex=53,Active=true},card)
		round(b,12) if not danger then local bs=stroke(b,hex("#34343E"),1) bs.Transparency=.4 end
		local bsc=make("UIScale",{Scale=1},b)
		b.MouseEnter:Connect(function() tween(b,.15,{BackgroundColor3=danger and hex("#E5484D") or hex("#282830")}) end)
		b.MouseLeave:Connect(function() tween(b,.2,{BackgroundColor3=danger and hex("#E5484D") or hex("#23232B")}) tween(bsc,.15,{Scale=1}) end)
		b.MouseButton1Down:Connect(function() tween(bsc,.1,{Scale=.96}) end)
		b.MouseButton1Up:Connect(function() tween(bsc,.15,{Scale=1}) end)
		b.Activated:Connect(function()
			closePopup()
			if opt.callback then opt.callback() end
		end)
	end
end

closeBtn.Activated:Connect(function()
	popup({
		title="Close XYRO?",
		content="The script will close completely. You will need to execute it again to reopen.",
		options={
			{text="Cancel"},
			{text="Close",style="danger",callback=function()
				local tw=show(false) if tw then tw.Completed:Wait() end gui:Destroy()
			end},
		},
	})
end)

local snapEdge,lockPos=false,false
local dragging=false local dragInput
local dragStart,startCenter
-- garis vertikal di luar UI: satu-satunya cara menggeser
local dragHandle=make("TextButton",{Text="",AutoButtonColor=false,AnchorPoint=Vector2.new(0,.5),Position=UDim2.new(1,2,.5,0),Size=UDim2.fromOffset(28,150),BackgroundTransparency=1,ZIndex=60},main)
local dragLine=make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(5,100),BackgroundColor3=hex("#F5F5F8"),BackgroundTransparency=.55,BorderSizePixel=0,ZIndex=61},dragHandle)
round(dragLine,3)
-- batas geser: garis tetap berada di layar, jadi UI selalu bisa ditarik kembali
local function clampPos(x,y)
 local v=gui.AbsoluteSize
 local halfW=main.Size.X.Offset*base/2
 local minX=-v.X/2-halfW
 local maxX=math.max(minX,v.X/2-halfW-30*base)
 return math.clamp(x,minX,maxX),math.clamp(y,-v.Y/2,math.max(-v.Y/2,v.Y/2-40))
end
dragHandle.InputBegan:Connect(function(input)
 if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
 if lockPos or dragging then return end
 dragging=true dragInput=input dragStart=input.Position
 stopTweens(main) mainPos=main.Position startCenter=main.Position
 tween(dragLine,.15,{BackgroundTransparency=0,Size=UDim2.fromOffset(6,120)})
end)
-- sesuaikan posisi kalau ukuran layar berubah (rotasi / beda device)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
 task.defer(function()
  local x,y=clampPos(mainPos.X.Offset,mainPos.Y.Offset)
  mainPos=UDim2.new(.5,x,.5,y) main.Position=mainPos
 end)
end)
local c1=UIS.InputChanged:Connect(function(input)
 if not dragging or not dragInput or not sameDrag(dragInput,input) then return end
 if input.UserInputType~=Enum.UserInputType.MouseMovement and input.UserInputType~=Enum.UserInputType.Touch then return end
 local delta=input.Position-dragStart
 local x,y=clampPos(startCenter.X.Offset+delta.X,startCenter.Y.Offset+delta.Y)
 main.Position=UDim2.new(0.5,x,0.5,y)
 mainPos=main.Position
end)
local c2=UIS.InputEnded:Connect(function(input)
 if input==dragInput then dragging=false dragInput=nil tween(dragLine,.2,{BackgroundTransparency=.55,Size=UDim2.fromOffset(5,100)}) end
end)
local c3=UIS.WindowFocusReleased:Connect(function() if dragging then dragging=false dragInput=nil tween(dragLine,.2,{BackgroundTransparency=.55,Size=UDim2.fromOffset(5,100)}) end end)
gui.Destroying:Connect(function()
 c1:Disconnect() c2:Disconnect() c3:Disconnect()
 if camConn then camConn:Disconnect() camConn=nil end
 if cameraChangedConn then cameraChangedConn:Disconnect() cameraChangedConn=nil end
 table.clear(activeTweens)
end)

local config={}
local function save(flag,v) if flag then config[flag]=v end end
local function load(flag,default) if flag and config[flag]~=nil then return config[flag] end return default end

local window={Popup=function(self,opts) popup(opts or self) end}
window.AddPage=function(self,nm,iconName,categoryName) return addPage(nm,iconName,categoryName) end
window.CreateSidebarSection=function(self,name) return createSidebarSection(name) end
window.Internal={UIS=UIS,gui=gui,make=make,round=round,stroke=stroke,hex=hex,tween=tween,text=text,box=box,gradient=gradient,lucideIcon=lucideIcon,features=features,save=save,load=load,config=config,connect=connect,isPress=isPress,BORDER=BORDER,CARD=CARD,LIGHT=LIGHT,GRAY=GRAY,DIM=DIM,GREEN=GREEN,BOLD=BOLD,pages=pages}

-- ELEMENTS
-- Tab -> Section -> element. Semua elemen punya: Set, Get, SetVisible, SetTitle, Lock, Unlock, Destroy
do
 local TextService=game:GetService("TextService")
 local ROW,RADIUS,PAD,GAP=48,10,14,8
 local TITLE_H,DESC_SIZE=18,11
 local STYLES={
  normal={bg=CARD,hover=CARD2,press=hex("#26262C"),line=hex("#4A4A52"),lineHover=hex("#9E9EA6"),title=LIGHT,desc=GRAY,icon=LIGHT,right="chevron-right"},
  copy={bg=CARD,hover=CARD2,press=hex("#26262C"),line=hex("#4A4A52"),lineHover=hex("#9E9EA6"),title=LIGHT,desc=GRAY,icon=LIGHT,right="copy"},
  danger={bg=hex("#2A1216"),hover=hex("#36171C"),press=hex("#431C22"),line=hex("#8A2F35"),lineHover=hex("#E5484D"),title=hex("#FF6B70"),desc=hex("#B98A8D"),icon=hex("#FF6B70"),right="chevron-right"},
 }
 local tabs={}
 -- satu listener lepas-tekan untuk semua elemen (hemat koneksi)
 local held
 connect(UIS.InputEnded,function(i) if held and isPress(i) then local release=held held=nil release() end end)

 local function pageWidth() return main.Size.X.Offset-SIDE-1-20-10 end
 local function setIcon(img,name)
  local id=""
  if type(name)=="number" then id="rbxassetid://"..name
  elseif type(name)=="string" and name~="" then
   if string.find(name,"://",1,true) then id=name
   else pcall(function() local ic=IconsV2 and IconsV2.GetIcon and IconsV2.GetIcon(name) if type(ic)=="string" then id=ic end end) end
  end
  img.Image=id
 end
 local function runCallback(title,fn,...)
  if type(fn)~="function" then return end
  local args=table.pack(...)
  task.spawn(function()
   local ok,err=pcall(function() fn(table.unpack(args,1,args.n)) end)
   if not ok then warn("[XYRO] Callback error ("..title.."): "..tostring(err)) end
  end)
 end

 -- susun posisi semua section + elemen di satu tab
 local function layoutTab(tab,anim)
  local w=pageWidth() local y=2
  local function place(o,pos,size)
   o.Size=size
   if anim then tween(o,.25,{Position=pos}) else stopTweens(o) o.Position=pos end
  end
  for _,sec in ipairs(tab.sections) do
   local sy=sec.title~="" and 26 or 0
   for _,el in ipairs(sec.elements) do
    if el.visible then
     local h=el.measure(w)
     place(el.holder,UDim2.fromOffset(0,sy),UDim2.fromOffset(w,h))
     sy=sy+h+GAP
    end
   end
   place(sec.frame,UDim2.fromOffset(2,y),UDim2.fromOffset(w,sy))
   y=y+sy+6
  end
  tab.scroll.CanvasSize=UDim2.fromOffset(0,y)
 end
 main:GetPropertyChangedSignal("Size"):Connect(function() for _,tab in pairs(tabs) do layoutTab(tab,false) end end)

 local function createButton(sec,opts)
  opts=type(opts)=="table" and opts or {}
  local tab=sec.tab
  local state={Title="Button",Desc="",Icon=nil,Style="Normal",CopyText=nil,Callback=nil}
  local locked,hover,pressed,destroyed,feedback=false,false,false,false,0
  local el={visible=true}
  -- holder = ukuran tetap untuk layout, jadi animasi tekan tidak menggeser elemen lain
  local holder=make("Frame",{Name="Button",BackgroundTransparency=1,ZIndex=11},sec.frame) el.holder=holder
  local btn=make("TextButton",{Text="",AutoButtonColor=false,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromScale(1,1),BackgroundColor3=CARD,BorderSizePixel=0,ZIndex=11},holder)
  round(btn,RADIUS)
  local line=stroke(btn,hex("#4A4A52"),1)
  gradient(line,90,{ColorSequenceKeypoint.new(0,Color3.new(1,1,1)),ColorSequenceKeypoint.new(1,hex("#8A8A92"))})
  local press=make("UIScale",{Scale=1},btn)
  local icon=lucideIcon(btn,"",PAD,0,18,LIGHT) icon.AnchorPoint=Vector2.new(0,.5) icon.Position=UDim2.new(0,PAD,.5,0) icon.ZIndex=12
  local title=text(btn,"",UDim2.fromOffset(PAD,0),UDim2.fromOffset(100,TITLE_H),13) title.ZIndex=12 title.TextTruncate=Enum.TextTruncate.AtEnd
  local desc=text(btn,"",UDim2.fromOffset(PAD,0),UDim2.fromOffset(100,14),DESC_SIZE,GRAY) desc.ZIndex=12 desc.TextWrapped=true desc.TextYAlignment=Enum.TextYAlignment.Top
  local right=lucideIcon(btn,"",0,0,16,GRAY) right.AnchorPoint=Vector2.new(.5,.5) right.Position=UDim2.new(1,-(PAD+8),.5,0) right.ZIndex=12
  local rightScale=make("UIScale",{Scale=1},right)

  local function look() return STYLES[string.lower(tostring(state.Style))] or STYLES.normal end
  local function paint(t)
   local s=look() local fade=locked and .55 or 0
   tween(btn,t,{BackgroundColor3=pressed and s.press or hover and s.hover or s.bg})
   tween(line,t,{Color=(hover or pressed) and s.lineHover or s.line})
   tween(press,t,{Scale=pressed and .975 or 1})
   tween(title,t,{TextColor3=s.title,TextTransparency=fade})
   tween(desc,t,{TextColor3=s.desc,TextTransparency=fade})
   tween(icon,t,{ImageColor3=s.icon,ImageTransparency=fade})
   tween(right,t,{ImageColor3=s.desc,ImageTransparency=fade})
  end
  local function setRight(name,pop)
   setIcon(right,name)
   if pop then rightScale.Scale=.6 tween(rightScale,.3,{Scale=1},Enum.EasingStyle.Back) end
  end
  local function refreshRight(pop) setRight(locked and "lock" or look().right,pop) end
  function el.measure(w)
   local hasIcon=state.Icon~=nil and state.Icon~=false and state.Icon~=""
   local x=hasIcon and PAD+30 or PAD
   local tw=math.max(40,w-x-PAD-28)
   local dh=0
   if state.Desc~="" then dh=math.ceil(TextService:GetTextSize(state.Desc,DESC_SIZE,BOLD,Vector2.new(tw,1000)).Y)+2 end
   local block=TITLE_H+(dh>0 and dh+1 or 0)
   local h=math.max(ROW,block+18)
   local top=math.floor((h-block)/2)
   icon.Visible=hasIcon
   title.Position=UDim2.fromOffset(x,top) title.Size=UDim2.fromOffset(tw,TITLE_H)
   desc.Visible=dh>0 desc.Position=UDim2.fromOffset(x,top+TITLE_H+1) desc.Size=UDim2.fromOffset(tw,dh)
   return h
  end
  local feature={state.Title,"Button",tab.name}
  features[#features+1]=feature
  local function apply(o)
   if o.Title~=nil then state.Title=tostring(o.Title) end
   if o.Desc~=nil then state.Desc=o.Desc and tostring(o.Desc) or "" end
   if o.Icon~=nil then state.Icon=o.Icon or nil end
   if o.Style~=nil then state.Style=o.Style end
   if o.CopyText~=nil then state.CopyText=o.CopyText end
   if o.Callback~=nil then state.Callback=o.Callback end
   feedback=feedback+1 -- batalkan teks "Copied!" yang masih berjalan
   title.Text=state.Title desc.Text=state.Desc setIcon(icon,state.Icon) feature[1]=state.Title
   refreshRight(false) paint(.2)
  end
  local function flash(message,iconName)
   feedback=feedback+1 local id=feedback
   title.Text=message setRight(iconName,true)
   task.delay(1.2,function()
    if destroyed or id~=feedback then return end
    title.Text=state.Title refreshRight(true)
   end)
  end

  local function release() pressed=false if not destroyed then paint(.2) end end
  btn.MouseEnter:Connect(function() if locked then return end hover=true paint(.2) end)
  btn.MouseLeave:Connect(function() hover=false pressed=false if not destroyed then paint(.25) end end)
  btn.InputBegan:Connect(function(i)
   if locked or not isPress(i) then return end
   local touch=i.UserInputType==Enum.UserInputType.Touch
   if held then held() end
   pressed=true paint(.1)
   held=function() if touch then hover=false end release() end -- HP: warna hover tidak nyangkut
  end)
  btn.Activated:Connect(function()
   if locked or destroyed then return end
   if string.lower(tostring(state.Style))=="copy" then
    local value=state.CopyText
    if type(value)=="function" then local ok,result=pcall(value) value=ok and result or nil end
    local copy=setclipboard or toclipboard
    local ok=value~=nil and copy and pcall(copy,tostring(value))
    flash(ok and "Copied!" or "Copy failed",ok and "check" or "x")
    if ok then runCallback(state.Title,state.Callback,tostring(value)) end
   else
    runCallback(state.Title,state.Callback)
   end
  end)

  local api={Type="Button"}
  function api:Set(value) if destroyed then return self end apply(type(value)=="table" and value or {Title=value}) layoutTab(tab,true) return self end
  function api:Get() return {Title=state.Title,Desc=state.Desc,Icon=state.Icon,Style=state.Style,CopyText=state.CopyText,Locked=locked,Visible=el.visible} end
  function api:SetTitle(value) return self:Set({Title=value}) end
  function api:SetVisible(value)
   if destroyed then return self end
   el.visible=value and true or false holder.Visible=el.visible layoutTab(tab,true) return self
  end
  function api:Lock() if destroyed or locked then return self end locked=true hover=false pressed=false feedback=feedback+1 title.Text=state.Title refreshRight(true) paint(.2) return self end
  function api:Unlock() if destroyed or not locked then return self end locked=false refreshRight(true) paint(.2) return self end
  function api:Destroy()
   if destroyed then return end
   destroyed=true feedback=feedback+1
   local i=table.find(sec.elements,el) if i then table.remove(sec.elements,i) end
   local f=table.find(features,feature) if f then table.remove(features,f) end
   for _,o in ipairs({holder,btn,line,press,title,desc,icon,right,rightScale}) do stopTweens(o) end
   holder:Destroy() -- ikut memutus semua koneksi di dalamnya
   layoutTab(tab,true)
  end
  apply(opts)
  sec.elements[#sec.elements+1]=el
  layoutTab(tab,false)
  return api
 end

 -- wadah dasar untuk elemen (Tab dan Section versi lengkap menyusul di gilirannya)
 window.CreateTab=function(self,opts)
  opts=type(opts)=="table" and opts or {Title=opts}
  local name=tostring(opts.Title or "Tab")
  if tabs[name] then return tabs[name].api end
  local page=addPage(name,opts.Icon,opts.Category)
  local tab={name=name,sections={},api={}} tabs[name]=tab
  tab.scroll=make("ScrollingFrame",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=hex("#3A3A42"),ScrollingDirection=Enum.ScrollingDirection.Y,CanvasSize=UDim2.new(),ZIndex=10},page)
  tab.api.CreateSection=function(_,o)
   o=type(o)=="table" and o or {Title=o}
   local sec={tab=tab,elements={},title=tostring(o.Title or "")}
   sec.frame=make("Frame",{Name="Section",BackgroundTransparency=1,ZIndex=10},tab.scroll)
   if sec.title~="" then text(sec.frame,sec.title,UDim2.fromOffset(2,0),UDim2.new(1,-4,0,20),12,GRAY).ZIndex=12 end
   tab.sections[#tab.sections+1]=sec
   layoutTab(tab,false)
   return {CreateButton=function(_,options) return createButton(sec,options) end}
  end
  return tab.api
 end
end

-- RESIZE (tarik pojok kanan bawah)
do
 for _,o in ipairs(main:GetChildren()) do
  if o:IsA("GuiObject") then
   local p,sz=o.Position,o.Size
   if p.Y.Scale==0 and p.Y.Offset>=300 then o.Position=UDim2.new(p.X.Scale,p.X.Offset,1,p.Y.Offset-392) end
   if sz.X.Scale==0 and sz.X.Offset>=600 then o.Size=UDim2.new(1,sz.X.Offset-660,sz.Y.Scale,sz.Y.Offset) sz=o.Size end
   if sz.Y.Scale==0 and sz.Y.Offset>=300 then o.Size=UDim2.new(sz.X.Scale,sz.X.Offset,1,sz.Y.Offset-392) end
  end
 end
 sideScroll.Size=UDim2.new(0,SIDE,1,-100)
 main:GetPropertyChangedSignal("Size"):Connect(function() shadow.Size=main.Size+UDim2.fromOffset(48,48) end)
 local clip=make("Frame",{Position=UDim2.new(1,-12,1,-12),Size=UDim2.fromOffset(22,22),BackgroundTransparency=1,ClipsDescendants=true,ZIndex=70},main)
 local arc=make("Frame",{Position=UDim2.fromOffset(-18,-18),Size=UDim2.fromOffset(36,36),BackgroundTransparency=1},clip)
 round(arc,18) local line=stroke(arc,Color3.new(1,1,1),3) line.Transparency=.4
 local hit=make("TextButton",{Text="",AnchorPoint=Vector2.new(1,1),Position=UDim2.new(1,0,1,0),Size=UDim2.fromOffset(40,40),BackgroundTransparency=1,ZIndex=71},main)
 local active,start,size,pos
 hit.InputBegan:Connect(function(i)
  if not active and isPress(i) then stopTweens(main) mainPos=main.Position active,start,size,pos=i,i.Position,main.Size,main.Position line.Transparency=0 end
 end)
 connect(UIS.InputChanged,function(i)
  if not active then return end
  if i~=active and not (active.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement) then return end
  local sc,d=scale.Scale,i.Position-start
  local w=math.clamp(size.X.Offset+d.X/sc,500,900)
  local h=math.clamp(size.Y.Offset+d.Y/sc,300,560)
  main.Size=UDim2.fromOffset(w,h)
  main.Position=pos+UDim2.fromOffset((w-size.X.Offset)*sc/2,(h-size.Y.Offset)*sc/2)
  mainPos=main.Position
 end)
 connect(UIS.InputEnded,function(i) if i==active then active=nil line.Transparency=.4 end end)
end

return window
