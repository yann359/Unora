import AVFoundation

struct PlaybackFault: LocalizedError {
    enum Kind: String, CaseIterable {
        case offline, timeout, expired, resolution, service, authorization, permission
        case preview, unsupported, truncated, noMatch, player, unavailable

        var message: String {
            switch self {
            case .offline: return "设备已离线，请连接互联网后重试。"
            case .timeout: return "音频请求超时，请稍后重试。"
            case .expired: return "播放地址已失效或被拒绝，请重新播放。"
            case .resolution: return "未获取到播放地址，请尝试其他音源。"
            case .service: return "平台或音频服务暂时不可用。"
            case .authorization: return "账号授权已失效，请重新连接。"
            case .permission: return "此曲目需要播放权限，请在原平台确认。"
            case .preview: return "当前仅提供试听。"
            case .unsupported: return "暂不支持此音频格式。"
            case .truncated: return "音频数据不完整，请重新播放。"
            case .noMatch: return "未找到可播放的同版本音源。"
            case .player: return "播放器发生异常，请重新播放。"
            case .unavailable: return "此音源暂不可用，请尝试其他音源。"
            }
        }
    }

    let kind: Kind
    let code: Int
    let status: Int?
    var errorDescription: String? { kind.message }
    var transient: Bool { [.offline, .timeout, .truncated, .service].contains(kind) }

    init(_ kind: Kind, code: Int = 0, status: Int? = nil) {
        self.kind = kind
        self.code = code
        self.status = status
    }

    init(http: Int) {
        let kind: Kind
        switch http {
        case 401: kind = .authorization
        case 403, 404, 410: kind = .expired
        case 408, 504: kind = .timeout
        case 416: kind = .truncated
        default: kind = .service
        }
        self.init(kind, code: http, status: http)
    }

    init(_ error: Error?, default fallback: Kind = .player) {
        if let fault = error as? PlaybackFault { self = fault; return }
        if let account = error as? MusicAccountError {
            switch account {
            case .timeout: self.init(.timeout)
            case .expired, .invalidToken: self.init(.authorization)
            case .denied: self.init(.permission)
            default: self.init(.service)
            }
            return
        }
        var current = error as NSError?
        for _ in 0..<6 {
            guard let e = current else { break }
            if e.domain == NSURLErrorDomain {
                let kind: Kind
                switch URLError.Code(rawValue: e.code) {
                case .notConnectedToInternet: kind = .offline
                case .timedOut: kind = .timeout
                case .networkConnectionLost, .cannotDecodeRawData: kind = .truncated
                case .userAuthenticationRequired: kind = .authorization
                case .noPermissionsToReadFile: kind = .permission
                case .fileDoesNotExist, .resourceUnavailable: kind = .unavailable
                case .cannotDecodeContentData, .unsupportedURL: kind = .unsupported
                default: kind = .service
                }
                self.init(kind, code: e.code); return
            }
            if e.domain == AVFoundationErrorDomain {
                switch e.code {
                case AVError.Code.decoderNotFound.rawValue, AVError.Code.decodeFailed.rawValue,
                     AVError.Code.fileFormatNotRecognized.rawValue:
                    self.init(.unsupported, code: e.code); return
                case AVError.Code.contentIsProtected.rawValue:
                    self.init(.permission, code: e.code); return
                default: break
                }
            }
            current = e.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        self.init(fallback, code: (error as NSError?)?.code ?? 0)
    }
}
