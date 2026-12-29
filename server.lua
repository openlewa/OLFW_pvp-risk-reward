local bountyByCitizen = {}

local function getPlayer(src)
    return exports['nd-pvp-bridge']:GetPlayer(src)
end

local function getCitizenId(src)
    local player = getPlayer(src)
    return player and tostring(player.id) or nil
end

local function getZoneType(src)
    return Player(src).state.pvpZoneType or 'world'
end

local function removeMoneyFlexible(player, amount, reason)
    local deducted = 0
    local cash = player.cash or 0
    local bank = player.bank or 0

    if cash > 0 then
        local take = math.min(amount, cash)
        if player.deductMoney('cash', take, reason) then
            deducted += take
            amount -= take
        end
    end

    if amount > 0 and bank > 0 then
        local take = math.min(amount, bank)
        if player.deductMoney('bank', take, reason) then
            deducted += take
        end
    end

    return deducted
end

local function applyDeathCost(src)
    local zoneType = getZoneType(src)
    if zoneType == 'safe' or zoneType == 'event' then return 0 end

    local player = getPlayer(src)
    if not player then return 0 end

    local deducted = removeMoneyFlexible(player, Config.DeathCost, 'pvp-death-cost')
    if deducted > 0 then
        exports['nd-pvp-bridge']:Notify(src, ('PvP-Todeskosten: -$%d'):format(deducted), 'error')
    end

    return deducted
end

AddEventHandler('baseevents:onPlayerDied', function()
    applyDeathCost(source)
end)

AddEventHandler('nd-pvp-revive:server:respawned', function(src)
    local player = getPlayer(src)
    if not player then return end

    local deducted = removeMoneyFlexible(player, Config.RespawnHealCost, 'pvp-heal-cost')
    if deducted > 0 then
        exports['nd-pvp-bridge']:Notify(src, ('Heal-/Respawn-Kosten: -$%d'):format(deducted), 'error')
    end
end)

AddEventHandler('baseevents:onPlayerKilled', function(killedBy)
    local victim = source
    local killer = tonumber(killedBy)
    if not killer or killer <= 0 or killer == victim then return end

    local victimZone = getZoneType(victim)
    if victimZone == 'safe' or victimZone == 'event' then return end

    applyDeathCost(victim)

    local victimPlayer = getPlayer(victim)
    local killerPlayer = getPlayer(killer)
    if not victimPlayer or not killerPlayer then return end

    local victimCid = tostring(victimPlayer.id)
    local killerCid = tostring(killerPlayer.id)
    if not victimCid or not killerCid then return end

    local victimBounty = bountyByCitizen[victimCid] or 0
    local cashLoot = math.min(victimPlayer.cash or 0, Config.MaxLootCashPerKill)
    local cashTaken = removeMoneyFlexible(victimPlayer, cashLoot, 'pvp-loot-loss')

    local reward = Config.BaseKillReward + victimBounty + cashTaken
    if reward > 0 then
        killerPlayer.addMoney('cash', reward, 'pvp-kill-reward')
        exports['nd-pvp-bridge']:Notify(killer, ('PvP Reward: +$%d'):format(reward), 'success')
    end

    bountyByCitizen[victimCid] = 0
    bountyByCitizen[killerCid] = (bountyByCitizen[killerCid] or 0) + Config.BountyPerKill
end)

CreateThread(function()
    local hookId = exports.ox_inventory:registerHook('buyItem', function(payload)
        local src = payload.source
        local itemName = payload.itemName
        local totalPrice = payload.totalPrice or 0
        if totalPrice <= 0 then return true end

        local isAmmo = Config.AmmoNames[itemName] == true
        local isArmor = Config.ArmorNames[itemName] == true
        if not isAmmo and not isArmor then return true end

        local fee = math.floor(totalPrice * (Config.AmmoArmorFeePercent / 100))
        if fee <= 0 then return true end

        local player = getPlayer(src)
        if not player then return true end

        if removeMoneyFlexible(player, fee, 'pvp-ammo-armor-fee') >= fee then
            exports['nd-pvp-bridge']:Notify(src, ('PvP Zuschlag (%s): -$%d'):format(isAmmo and 'Ammo' or 'Armor', fee), 'inform')
        end

        return true
    end)

    if not hookId then
        lib.print.error('pvp-risk-reward: ox_inventory buyItem hook registration failed')
    end
end)

exports('GetBounty', function(source)
    local citizenid = getCitizenId(source)
    return citizenid and (bountyByCitizen[citizenid] or 0) or 0
end)
