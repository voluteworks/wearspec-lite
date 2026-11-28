-- ==========================================================================
-- WearSpec Lite v1.0 - Universal Mechanical & Hydraulic Realism Engine
-- Copyright (c) 2026 VoluteWorks. All Rights Reserved.
-- Standalone BeamNG.drive Vehicle Auto-Extension (Zero JBeam edits).
-- ==========================================================================
local M = {}

local WHEEL_LIST = {"FL", "FR", "RL", "RR"}
local lang = "en" -- Switch via Vehicle Lua console: extensions.auto_wearspec_lite.setLanguage("ru")

local function clamp(x, lo, hi)
  if x < lo then return lo end
  if x > hi then return hi end
  return x
end

local function isPlayerCar()
  return playerInfo and playerInfo.firstPlayerSeated == true
end

local function loc(ruText, enText)
  return (lang == "ru") and ruText or enText
end

local function mapWheelCorner(name)
  if not name then return nil end
  local n = tostring(name)
  if n == "FL" or n == "FR" or n == "RL" or n == "RR" then return n end
  local pref = n:sub(1, 2)
  if pref == "FL" or pref == "FR" or pref == "RL" or pref == "RR" then return pref end
  return nil
end

local messageCooldown = 0
local function notify(ruMsg, enMsg, duration, category, force)
  if not isPlayerCar() then return end
  if not force and messageCooldown > 0 then return end
  if guihooks and guihooks.message then
    guihooks.message(loc(ruMsg, enMsg), duration or 4.5, category or "wearspecLite")
  end
  if not force then messageCooldown = 3.5 end
end

local mainEngine = nil
local isSupported = false
local baseWheelTorque = {}

local state = {
  simTime = 0,
  isDiesel = false,
  isElectric = false,
  hasTurbo = false,
  isAutomatic = false,

  engHealth = 1.0,
  appliedTorque = 1.0,
  seized = false,
  overRevCooldown = 0,
  coldTime = 0, coldWarned = false,
  oilThinWarned = false,
  lugTimer = 0, knockCutTimer = 0,
  turboTemp = 90.0, turboHealth = 1.0, turboCokeCount = 0,
  turboDead = false, cooldownHint = false,
  runTime = 0, wasRunning = false,

  starterHeat = 0, starterCooldown = 0, starterWarned = false,
  clutchHeat = 0, clutchWarn = false,

  boilTemp = 205,
  vacReserve = 1.0, vacWarn = false,
  pumpBoost = 0.0, prevBrake = 0.0,
  corners = {},

  celActive = false, celLight = 0,
  oilLight = 0, batteryLight = 0,
  brakeWarnActive = false, brakeWarnLight = 0
}

local function restoreBaseBrakes()
  if wheels and wheels.wheelRotators then
    for id, wd in pairs(wheels.wheelRotators) do
      if baseWheelTorque[id] then wd.brakeTorque = baseWheelTorque[id] end
    end
  end
end

local function restoreEngineScales()
  if mainEngine and state.appliedTorque > 0.05 and math.abs(state.appliedTorque - 1.0) > 0.005 then
    if mainEngine.scaleOutputTorque then mainEngine:scaleOutputTorque(1.0 / state.appliedTorque) end
    state.appliedTorque = 1.0
  end
end

local function resetState()
  restoreBaseBrakes()
  restoreEngineScales()
  baseWheelTorque = {}

  mainEngine = powertrain and powertrain.getDevice("mainEngine")
  local hasWheels = (wheels and wheels.wheelRotators and next(wheels.wheelRotators) ~= nil)
  isSupported = (mainEngine ~= nil) or hasWheels

  if wheels and wheels.wheelRotators then
    for id, wd in pairs(wheels.wheelRotators) do baseWheelTorque[id] = wd.brakeTorque or 0 end
  end

  local reqFuel = (mainEngine and mainEngine.requiredEnergyType)
    or (v and v.data and v.data.mainEngine and v.data.mainEngine.requiredEnergyType) or "gasoline"
  local fuelL = string.lower(tostring(reqFuel))
  local initOilT = (mainEngine and mainEngine.thermals and mainEngine.thermals.oilTemperature) or 80

  state.simTime = 0
  state.isDiesel = (fuelL == "diesel")
  state.isElectric = (mainEngine == nil) or (fuelL == "electricenergy") or (mainEngine.type == "electricMotor")
  state.hasTurbo = (not state.isElectric) and (
    (mainEngine and mainEngine.turbocharger and mainEngine.turbocharger.isExisting)
    or (v and v.data and v.data.turbocharger ~= nil) or false
  )
  state.isAutomatic = (powertrain and powertrain.getDevice("torqueConverter") ~= nil) or false

  state.engHealth = 1.0; state.appliedTorque = 1.0; state.seized = false
  state.overRevCooldown = 0; state.coldTime = 0; state.coldWarned = false
  state.oilThinWarned = false; state.lugTimer = 0; state.knockCutTimer = 0
  state.turboTemp = clamp(initOilT * 1.35, 25, 145)
  state.turboHealth = 1.0; state.turboCokeCount = 0
  state.turboDead = false; state.cooldownHint = false; state.runTime = 0; state.wasRunning = false

  state.starterHeat = 0; state.starterCooldown = 0; state.starterWarned = false
  state.clutchHeat = 0; state.clutchWarn = false

  state.boilTemp = 205; state.vacReserve = 1.0; state.vacWarn = false
  state.pumpBoost = 0; state.prevBrake = 0
  state.celActive = false; state.celLight = 0
  state.oilLight = 0; state.batteryLight = 0
  state.brakeWarnActive = false; state.brakeWarnLight = 0

  state.corners = {}
  for _, wn in ipairs(WHEEL_LIST) do
    state.corners[wn] = { fluidTemp = 28.0, boil = 0.0, boilNotified = false }
  end
  messageCooldown = 0
end

local function applyElectricsOverrides()
  if not isSupported or not isPlayerCar() or not electrics or not electrics.values then return end
  local ev = electrics.values
  if (ev.ignitionLevel or 0) >= 1 then
    if state.celActive then ev.checkengine = state.celLight; ev.celwarn = state.celLight end
    if state.oilLight == 1 then ev.oil = 1; ev.oilwarn = 1; ev.lowpressure = 1 end
    if state.batteryLight == 1 then ev.batterywarn = 1 end
    ev.brakewarn = state.brakeWarnLight
    if state.brakeWarnActive and (ev.parkingbrake or 0) < 0.1 then
      ev.parkingbrakelight = state.brakeWarnLight
    end
  end
end

local function installHooks()
  if electrics and electrics.updateGFX then
    electrics._wsLitePost = applyElectricsOverrides
    if not electrics._wsLiteHooked then
      local origE = electrics.updateGFX
      electrics._wsLiteHooked = true
      electrics.updateGFX = function(dt)
        origE(dt)
        if electrics._wsLitePost then electrics._wsLitePost() end
      end
    end
  end
  if controller and controller.updateGFX then
    controller._wsLitePost = applyElectricsOverrides
    if not controller._wsLiteHooked then
      local origC = controller.updateGFX
      controller._wsLiteHooked = true
      controller.updateGFX = function(dt)
        origC(dt)
        if controller._wsLitePost then controller._wsLitePost() end
      end
    end
  end
end

local function updateGFX(dt)
  if not isSupported or not isPlayerCar() then return end
  dt = math.min(dt or 0, 0.1)
  if dt <= 0 then return end
  state.simTime = state.simTime + dt
  if messageCooldown > 0 then messageCooldown = math.max(0, messageCooldown - dt) end

  local ev = electrics and electrics.values
  local speedMS = (ev and ev.airspeed) or (obj and obj.getVelocity and obj:getVelocity():length()) or 0
  local brakeInput = (ev and ev.brake) or 0
  local clutchInput = (ev and ev.clutch) or 0
  local throttle = (ev and ev.throttle) or 0
  local ignLevel = (ev and ev.ignitionLevel) or 0
  local boostPSI = (ev and ev.turboBoost) or 0

  local rpm, maxRPM, idleRPM, load = 0, 6500, 750, throttle
  local isCranking, engineRunning = false, false
  local coolantTemp, oilTemp = 85, 90

  if mainEngine and not state.isElectric then
    rpm = mainEngine.outputRPM or 0
    maxRPM = math.max(mainEngine.maxRPM or 6500, 3000)
    idleRPM = mainEngine.idleRPM or 750
    load = mainEngine.engineLoad or throttle
    isCranking = ((mainEngine.starterEngagedCoef or 0) > 0.05) or (ignLevel == 3)
    engineRunning = (rpm > 320) and not isCranking and not mainEngine.isStalled and not mainEngine.isDisabled
    coolantTemp = (mainEngine.thermals and mainEngine.thermals.coolantTemperature) or 85
    oilTemp = (mainEngine.thermals and mainEngine.thermals.oilTemperature) or 90
  else
    engineRunning = (state.isElectric and ignLevel >= 2)
  end

  local keyOnBulbCheck = (not state.isElectric) and (ignLevel >= 2) and (not engineRunning)
  state.celActive = false; state.celLight = 0
  state.oilLight = keyOnBulbCheck and 1 or 0
  state.batteryLight = keyOnBulbCheck and 1 or 0

  -- 1. Starter thermal protection (~13s continuous cranking + cooling)
  if not state.isElectric then
    if state.starterCooldown > 0 then
      state.starterCooldown = math.max(0, state.starterCooldown - dt)
      state.starterHeat = math.max(0, state.starterHeat - 0.13 * dt)
      if isCranking and electrics and electrics.setIgnitionLevel then
        electrics.setIgnitionLevel(2)
        notify("СТАРТЕР: Перегрет, ждите " .. tostring(math.ceil(state.starterCooldown)) .. " сек.",
               "STARTER: Overheated, wait " .. tostring(math.ceil(state.starterCooldown)) .. "s.", 3, "wsLiteStart")
      end
    elseif isCranking and not engineRunning then
      state.starterHeat = clamp(state.starterHeat + 0.075 * dt, 0, 1)
      if state.starterHeat >= 0.72 and not state.starterWarned then
        state.starterWarned = true
        notify("СТАРТЕР: Сильно греется, сделайте паузу!", "STARTER: Getting hot, pause cranking!", 3.5, "wsLiteStartWarn")
      end
      if state.starterHeat >= 1.0 then
        state.starterCooldown = 8.0; state.starterWarned = false
        if electrics and electrics.setIgnitionLevel then electrics.setIgnitionLevel(2) end
        notify("СТАРТЕР: Перегрев обмотки! Пауза 8 секунд.", "STARTER: Overheated from extended cranking! 8s cooldown.", 5, "wsLiteStart", true)
      end
    else
      state.starterHeat = math.max(0, state.starterHeat - 0.10 * dt)
      if state.starterHeat < 0.45 then state.starterWarned = false end
    end
  end

  -- 2. Engine realism (Money-Shift, Cold Oil, Hot Oil, Lugging Knock, Turbo C)
  if mainEngine and not state.isElectric then
    if state.overRevCooldown > 0 then state.overRevCooldown = math.max(0, state.overRevCooldown - dt) end
    if state.knockCutTimer > 0 then
      state.knockCutTimer = math.max(0, state.knockCutTimer - dt)
      if mainEngine.cutIgnition then mainEngine:cutIgnition(0.15) end
    end

    local rpmFrac = clamp(rpm / maxRPM, 0, 1.35)
    local posBoost = math.max(0, boostPSI)
    if engineRunning then state.runTime = state.runTime + dt end

    if engineRunning and not state.seized and state.overRevCooldown <= 0 and rpm > (maxRPM * 1.07) then
      local exc = (rpm / maxRPM) - 1.0; state.overRevCooldown = 1.2
      if exc >= 0.22 then
        state.seized = true; state.engHealth = 0
        if mainEngine.lockUp then mainEngine:lockUp() elseif mainEngine.disable then mainEngine:disable() end
        notify("КРИТИЧНО: Мисшифт, встреча клапанов с поршнями! Мотор заклинил.",
               "CRITICAL: Money-shift over-rev, valve-to-piston seizure!", 8, "wsLiteFatal", true)
      else
        state.engHealth = math.max(0.10, state.engHealth - clamp(exc * 1.35, 0.08, 0.35))
        notify("ОПАСНОСТЬ: Перекрут двигателя (" .. tostring(math.floor(rpm)) .. " об/мин)!",
               "DANGER: Engine over-revved (" .. tostring(math.floor(rpm)) .. " RPM)!", 5.5, "wsLiteOverRev", true)
      end
    end

    if engineRunning and oilTemp < 55 and (rpm > maxRPM * 0.68 or posBoost > 5.5) then
      state.coldTime = state.coldTime + dt
      if state.coldTime > 2.0 and not state.coldWarned then
        state.coldWarned = true
        notify("ДВИГАТЕЛЬ: Холодное масло (" .. tostring(math.floor(oilTemp)) .. " C)! Прогрейте мотор.",
               "ENGINE: Cold oil (" .. tostring(math.floor(oilTemp)) .. " C)! Warm up before pushing.", 4.5)
      end
      if state.coldTime > 5.0 then state.engHealth = math.max(0.25, state.engHealth - 0.0012 * dt) end
    elseif oilTemp >= 60 then state.coldTime = 0; state.coldWarned = false end

    local oilThin = (oilTemp > 122)
    if engineRunning and oilTemp > 136 then
      if not state.oilThinWarned then
        state.oilThinWarned = true
        notify("МАСЛО: Критический перегрев (" .. tostring(math.floor(oilTemp)) .. " C)! Риск проворота вкладышей.",
               "OIL: Critically overheated (" .. tostring(math.floor(oilTemp)) .. " C)! Bearing risk.", 6, "wsLiteOilHot", true)
      end
      state.engHealth = math.max(0, state.engHealth - 0.0035 * dt)
      if state.engHealth <= 0 and not state.seized then
        state.seized = true
        if mainEngine.lockUp then mainEngine:lockUp() elseif mainEngine.disable then mainEngine:disable() end
        notify("КРИТИЧНО: Провернуло вкладыши от перегрева масла!", "CRITICAL: Spun rod bearings from overheated oil!", 8, "wsLiteFatal", true)
      end
    elseif oilTemp < 126 then state.oilThinWarned = false end

    if engineRunning and not state.isDiesel and throttle > 0.85 and rpm > 900 and rpm < 1850 and speedMS > 6.0 and (coolantTemp > 98 or posBoost > 6.0) then
      state.lugTimer = state.lugTimer + dt
      if state.lugTimer > 1.6 then
        state.lugTimer = 0.6; state.knockCutTimer = 0.055
        state.engHealth = math.max(0.15, state.engHealth - 0.007)
        notify("ДВИГАТЕЛЬ: Детонация внатяг, переключитесь ниже!", "ENGINE: Low-RPM lugging knock, downshift!", 4.5)
      end
    else state.lugTimer = math.max(0, state.lugTimer - 0.8 * dt) end

    if state.hasTurbo then
      if engineRunning then
        local tgtT = 175.0 + (load * 255.0) + (rpmFrac * 155.0) + (posBoost * 18.5)
        state.turboTemp = state.turboTemp + (tgtT - state.turboTemp) * math.min(1, dt * ((tgtT > state.turboTemp) and 0.032 or 0.058))
        if state.turboTemp > 520 and speedMS < 1.5 and throttle < 0.05 and not state.cooldownHint then
          state.cooldownHint = true
          notify("ТУРБИНА: Картридж раскалён (" .. tostring(math.floor(state.turboTemp)) .. " C), остудите 20 сек на ХХ!",
                 "TURBO: Cartridge superheated (" .. tostring(math.floor(state.turboTemp)) .. " C), idle 20s before shutoff!", 5)
        elseif state.turboTemp < 430 then state.cooldownHint = false end
      else
        if state.wasRunning and state.runTime > 12.0 and state.turboTemp > 520.0 then
          state.turboCokeCount = state.turboCokeCount + 1
          state.turboHealth = math.max(0.05, state.turboHealth - 0.14)
          notify("ТУРБИНА: Горячее глушение (" .. tostring(math.floor(state.turboTemp)) .. " C)! Коксуется масло (" .. tostring(state.turboCokeCount) .. "/3).",
                 "TURBO: Hot shutdown (" .. tostring(math.floor(state.turboTemp)) .. " C)! Oil coking in bearings (" .. tostring(state.turboCokeCount) .. "/3).", 6, "wsLiteTurbo", true)
          if state.turboHealth <= 0.15 then state.turboDead = true end
        end
        state.turboTemp = math.max(25, state.turboTemp - (state.turboTemp - 25) * math.min(1, dt * 0.015))
        state.runTime = 0
      end
    elseif not engineRunning then state.runTime = 0 end
    state.wasRunning = engineRunning

    local tLoss = state.turboDead and 0.25 or ((state.turboHealth < 0.55) and ((0.55 - state.turboHealth) * 0.25) or 0)
    local tgtTq = clamp((0.68 + 0.32 * state.engHealth) - tLoss, 0.50, 1.0)
    if math.abs(tgtTq - state.appliedTorque) >= 0.02 and mainEngine.scaleOutputTorque then
      mainEngine:scaleOutputTorque(tgtTq / state.appliedTorque); state.appliedTorque = tgtTq
    end

    if ignLevel >= 1 then
      if keyOnBulbCheck or state.engHealth < 0.72 or state.turboHealth < 0.50 or coolantTemp > 106 then
        state.celActive = true; state.celLight = 1
      end
      if oilThin and engineRunning and rpm < (idleRPM + 230) and (math.floor(state.simTime * 6) % 2 == 0) then
        state.oilLight = 1
      end
    end
  end

  -- 3. Clutch slip overheat (Manual transmissions only)
  if not state.isAutomatic and not state.isElectric and engineRunning and clutchInput > 0.12 and clutchInput < 0.88 and throttle > 0.45 and rpm > 2200 then
    state.clutchHeat = clamp(state.clutchHeat + (0.09 * throttle * (rpm / 4000)) * dt, 0, 1)
    if state.clutchHeat > 0.72 and not state.clutchWarn then
      state.clutchWarn = true
      notify("СЦЕПЛЕНИЕ: Перегрев диска от пробуксовки, дайте остыть!", "CLUTCH: Overheating from slip, let it cool!", 5)
    end
  else
    state.clutchHeat = math.max(0, state.clutchHeat - 0.045 * dt)
    if state.clutchHeat < 0.40 then state.clutchWarn = false end
  end

  -- 4. Brake Fluid Boiling, Pedal Pumping & Vacuum Reserve
  state.brakeWarnActive = false; state.brakeWarnLight = 0
  if wheels and wheels.wheelRotators then
    local newPress = (brakeInput > 0.25 and state.prevBrake <= 0.25)
    if engineRunning then
      state.vacReserve = math.min(1.0, state.vacReserve + 0.85 * dt); state.vacWarn = false
    elseif newPress then
      state.vacReserve = math.max(0.0, state.vacReserve - 0.36)
      if state.vacReserve <= 0.05 and speedMS > 3.0 and not state.vacWarn then
        state.vacWarn = true
        notify("ТОРМОЗА: Мотор заглушен, вакуум кончился! Педаль дубовая.", "BRAKES: Engine off, vacuum booster depleted! Heavy pedal.", 4.5)
      end
    end

    local anyBoil, maxBoil = false, 0.0
    for _, wn in ipairs(WHEEL_LIST) do if state.corners[wn].boil > 0.10 then anyBoil = true end end
    if newPress and anyBoil then state.pumpBoost = clamp(state.pumpBoost + 0.20, 0, 0.42) end
    state.pumpBoost = math.max(0, state.pumpBoost - 0.22 * dt)
    state.prevBrake = brakeInput

    local vacM = 0.56 + 0.44 * state.vacReserve
    for id, wd in pairs(wheels.wheelRotators) do
      local cid = mapWheelCorner(wd.name)
      local c = cid and state.corners[cid]
      local baseT = baseWheelTorque[id]
      if c and baseT and baseT > 0 then
        local rotT = wd.brakeCoreTemperature or wd.brakeSurfaceTemperature or (26 + brakeInput * speedMS * 4.5)
        local tgtFl = 26.0 + math.max(0, rotT - 26.0) * 0.62
        local rate = (tgtFl > c.fluidTemp) and 0.048 or (0.014 + clamp(speedMS * 0.0025, 0, 0.055))
        c.fluidTemp = c.fluidTemp + (tgtFl - c.fluidTemp) * math.min(1, dt * rate)

        if c.fluidTemp > state.boilTemp then
          c.boil = clamp((c.fluidTemp - state.boilTemp) / 40.0, 0, 1)
          if c.boil > 0.12 and not c.boilNotified then
            c.boilNotified = true
            notify("ОПАСНОСТЬ [" .. cid .. "]: Закипела тормозуха (" .. tostring(math.floor(c.fluidTemp)) .. " C)! Качайте педаль.",
                   "DANGER [" .. cid .. "]: Brake fluid BOILING (" .. tostring(math.floor(c.fluidTemp)) .. " C)! Pump the pedal.", 6, "wsLiteBoil", true)
          end
        else
          c.boil = math.max(0, c.boil - 0.12 * dt)
          if c.fluidTemp < state.boilTemp - 16 then c.boilNotified = false end
        end
        if c.boil > maxBoil then maxBoil = c.boil end

        local boilM = clamp(1.0 - c.boil * 0.85 + state.pumpBoost, 0.08, 1.0)
        wd.brakeTorque = clamp(baseT * vacM * boilM, 50, 8000)
      end
    end

    if ignLevel >= 1 and maxBoil > 0.12 then
      state.brakeWarnActive = true
      state.brakeWarnLight = (math.floor(state.simTime * 5) % 2 == 0) and 1 or 0
    end
  end

  applyElectricsOverrides()
end

function M.setLanguage(l) lang = (l == "ru") and "ru" or "en" end

local function onInit()
  resetState()
  installHooks()
end

M.onInit = onInit
M.onReset = onInit
M.updateGFX = updateGFX

return M