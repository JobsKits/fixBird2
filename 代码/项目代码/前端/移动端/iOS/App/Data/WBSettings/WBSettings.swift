//
//  WBSettings.swift
//  RepairWorkbench
//
//  Created by Jobs on 2026年10月15日，星期四.
//

import Foundation

struct WBSettings: Equatable,
                   Sendable {

    var companyAddress = "合成演示地址：上海市示范路38号"
    var companyReceiver = "合成收件人"
    var companyPhone = "000-00000000"
    var reminderHours = 24
    var remarkLimit = 2000
    var demo = true
}
