//
//  BaseTableViewCellByValue2.swift
//  JobsInheritance
//
//  Created by Jobs on 2026年5月13日，星期三.
//

#if os(OSX)
import AppKit
#elseif os(iOS) || os(tvOS)
import UIKit
#endif

/// 左侧留一个图片的位置 + 左侧一个主标题 + 左侧一个副标题（紧贴主标题）

public class BaseTableViewCellByValue2: UITableViewCell {

    override init(
        style: UITableViewCell.CellStyle,
        reuseIdentifier: String?
    ) {
        super.init(style: .value2,
                   reuseIdentifier: reuseIdentifier)
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
