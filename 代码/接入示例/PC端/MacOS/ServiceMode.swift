//
//  ServiceMode.swift
//  啄木鸟维修平台接入示例
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Foundation

enum ServiceMode {
    enum Mode: String, Decodable {
        case production
        case demo = "synthetic_demo"
    }

    private struct ResponseBody: Decodable {
        let status: String
        let version: String
        let mode: Mode
    }

    static func read(
        origin: URL,
        session: URLSession = .shared
    ) async throws -> Mode {
        let url = origin.appendingPathComponent("api/v38/healthz")
        let request = URLRequest(url: url,
                                 cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 5)
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let body = try JSONDecoder().decode(ResponseBody.self,
                                            from: data)
        guard body.status == "ok", body.version == "3.8" else {
            throw URLError(.cannotParseResponse)
        }
        return body.mode
    }
}
