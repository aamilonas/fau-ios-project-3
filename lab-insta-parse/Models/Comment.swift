//
//  Comment.swift
//  lab-insta-parse
//
//  Created by Angelo Milonas on 10/5/25.
//

import Foundation
import ParseSwift

struct Comment: ParseObject {
    // required
    var objectId: String?
    var createdAt: Date?
    var updatedAt: Date?
    var ACL: ParseACL?
    var originalData: Data?

    // your fields
    var text: String?
    var user: User?      // who wrote it
    var post: Post?      // which post it belongs to
}
