// Created by Jobs.
import test from 'node:test';
import assert from 'node:assert/strict';
import { periodStart, deadline, stage, distribution, projectRows, monitorView } from '../../../../../代码/项目代码/前端/后台管理端/Web/workbench.mjs';

const now = Date.parse('2028-03-31T15:59:59.999Z');
const iso = text => Date.parse(text+'T00:00:00+08:00');
test('六个自然日窗口含当日，跨闰年和月底',()=>{
  for (const [key,start] of Object.entries({week:'2028-03-25',fortnight:'2028-03-17',month:'2028-03-01',quarter:'2028-01-01',half:'2027-10-01',year:'2027-04-01'})) {
    assert.equal(periodStart(key,now),iso(start));
  }
});
test('按创建时间筛选当前阶段，全部十二种工单状态只统计一次',()=>{
  const states = 'pending_intake pending_arrangement diagnosis_quotation pending_customer_confirmation pending_execution repairing pending_quality_check pending_delivery pending_acceptance settling pending_completion completed'.split(' ');
  const rows=states.map(status=>({...stage(status),created:now}));
  rows.push({...stage('completed'),created:now+1},{...stage('completed'),created:NaN},{...stage('completed'),created:iso('2028-03-24')});
  assert.deepEqual(distribution(rows,'week',now).counts,[2,7,2,1]);
});
test('整单计划有独立截止日，余项不覆盖。完结后停止提醒',()=>{
  const data = {tasks:[{dueAt:'2020-01-01T11:00:00Z'}],status:'repairing',number:'1'};
  const plan = day=>projectRows([{...data,plannedCompletion:day}])[0].due;
  assert.equal(deadline(plan('2028-03-30'),data.status,now),'late');
  assert.equal(deadline(plan('2028-03-31'),data.status,now),'today');
  assert.equal(deadline(plan('2028-04-01'),data.status,now),'soon');
  assert.equal(deadline(plan('2028-04-02'),data.status,now),'');
  assert.equal(deadline(plan(''),data.status,now),'');
  assert.equal(deadline(plan('2028-03-29'),'completed',now),'');
});
test('监控超载、故障、过期及未配置均明确提示',()=>{
  const result={checkedAt:new Date(now).toISOString(),status:'failed',services:[{role:'message',stage:'pool',status:'overloaded',latencyMs:90},{role:'identity',stage:'database',status:'failed',latencyMs:180}]};
  assert.match(monitorView(result,now),/故障.*超载.*连接池.*数据库/);
  assert.match(monitorView(result,now+16000),/监测已过期/);
  assert.match(monitorView({status:'unconfigured'},now),/未配置监控/);
});
