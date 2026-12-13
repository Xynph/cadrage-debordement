'use strict';
const assert=require('node:assert/strict');
const {test}=require('node:test');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {advanceToNextMatch}=require('./helpers/monde-matchs.cjs');
const {worker}=require('./helpers/deepen-analytics-worker.cjs');

test('Monde : une vraie rencontre avec calendrier qualifié est capturée et reprise',t=>{const h=worker(t);let model=h.good('snapshot');h.good('player_match_history_enable',{context:model.clubLife.playerMatchHistory.context,confirmed:true});for(let i=0;i<8;i++){model=advanceToNextMatch(h.good('snapshot'),h.good);model=h.good('begin_match');if(model.live){h.good('delegate');model=settleClubMeetings(h.good('finish_round'),(command,payload)=>h.good(command,payload));}if(model.clubLife.playerMatchHistory.recordedMatches>0)break;}assert.ok(model.clubLife.playerMatchHistory.recordedMatches>0);const state=JSON.parse(h.export()).state,record=state.playerMatchHistory.matches[0];assert.ok(record.fixtureId);assert.ok(state.history.some(r=>r.fixtureId===record.fixtureId));const saved=h.export();h.restart();assert.ok(h.export()===saved,'reprise Monde identique');});
