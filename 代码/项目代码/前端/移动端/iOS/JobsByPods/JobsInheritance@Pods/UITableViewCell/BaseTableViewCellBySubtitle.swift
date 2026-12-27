//
//  BaseTableViewCellBySubtitle.swift
//  JobsInheritance
//
//  Created by Jobs on 2026年5月13日，星期三.
//

#if os(OSX)
import AppKit
#elseif os(iOS) || os(tvOS)
import UIKit
#endif

/// 左侧一张图 + 左侧一个主标题 + 左侧一个副标题（位于主标题垂直下方）

public class BaseTableViewCellBySubtitle: UITableViewCell {

    override init(
        style: UITableViewCell.CellStyle,
        reuseIdentifier: String?
    ) {
        super.init(style: .subtitle,
                   reuseIdentifier: reuseIdentifier)
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
