local FSM = {}

function FSM.updateState(npc, perception, memory)
    if perception.seesPlayer then
        if npc.hp <= npc.maxHp * 0.35 then
            npc.state = "take_cover"
        elseif npc.role == "flanker" and npc.pos:distTo(perception.playerPos) > 90 then
            npc.state = "flank"
        else
            npc.state = "combat"
        end
        return
    end

    if npc.squad and npc.squad.alertLevel == 2 and npc.squad.sharedTargetPos then
        if npc.role == "flanker" then
            npc.state = "flank"
        elseif npc.role == "support" then
            npc.state = "take_cover"
        else
            npc.state = "combat"
        end
        return
    end

    local targetPos = memory:getTargetOfInterest()
    if targetPos then
        npc.state = "investigate"
        return
    end

    npc.state = "patrol"
end

return FSM