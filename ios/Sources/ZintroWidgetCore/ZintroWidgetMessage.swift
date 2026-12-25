import Foundation

// MARK: - Typed catalog event payloads

public struct ZintroWidgetOpenPayload: Equatable, Sendable {
    public let reason: String?
    public let conversationId: String?

    public init(reason: String? = nil, conversationId: String? = nil) {
        self.reason = reason
        self.conversationId = conversationId
    }
}

public struct ZintroWidgetClosePayload: Equatable, Sendable {
    public let reason: String?

    public init(reason: String? = nil) {
        self.reason = reason
    }
}

public struct ZintroWidgetVisibilityPayload: Equatable, Sendable {
    public let visible: Bool
    public let panelVisible: Bool
    public let minimized: Bool
    public let documentVisible: Bool
    public let appForeground: Bool

    public init(
        visible: Bool = false,
        panelVisible: Bool = false,
        minimized: Bool = false,
        documentVisible: Bool = false,
        appForeground: Bool = false
    ) {
        self.visible = visible
        self.panelVisible = panelVisible
        self.minimized = minimized
        self.documentVisible = documentVisible
        self.appForeground = appForeground
    }
}

public struct ZintroWidgetConfigLoadedPayload: Equatable, Sendable {
    public let publicId: String?
    public let name: String?
    public let panel: String?
    public let description: String?
    public let enabledLocales: [String]
    public let unreadTotal: Int

    public init(
        publicId: String? = nil,
        name: String? = nil,
        panel: String? = nil,
        description: String? = nil,
        enabledLocales: [String] = [],
        unreadTotal: Int = 0
    ) {
        self.publicId = publicId
        self.name = name
        self.panel = panel
        self.description = description
        self.enabledLocales = enabledLocales
        self.unreadTotal = unreadTotal
    }
}

public struct ZintroWidgetConfigChangedPayload: Equatable, Sendable {
    public let publicId: String?
    public let source: String?
    public let name: String?
    public let panel: String?

    public init(
        publicId: String? = nil,
        source: String? = nil,
        name: String? = nil,
        panel: String? = nil
    ) {
        self.publicId = publicId
        self.source = source
        self.name = name
        self.panel = panel
    }
}

public struct ZintroWidgetMessageReceivedPayload: Equatable, Sendable {
    public let publicId: String?
    public let conversationId: String?
    public let messageId: String?
    public let senderType: String?
    public let createdAt: String?
    public let unreadCount: Int
    public let totalUnreadCount: Int
    public let preview: String?
    public let previewIncluded: Bool

    public init(
        publicId: String? = nil,
        conversationId: String? = nil,
        messageId: String? = nil,
        senderType: String? = nil,
        createdAt: String? = nil,
        unreadCount: Int = 0,
        totalUnreadCount: Int = 0,
        preview: String? = nil,
        previewIncluded: Bool = false
    ) {
        self.publicId = publicId
        self.conversationId = conversationId
        self.messageId = messageId
        self.senderType = senderType
        self.createdAt = createdAt
        self.unreadCount = unreadCount
        self.totalUnreadCount = totalUnreadCount
        self.preview = preview
        self.previewIncluded = previewIncluded
    }
}

public struct ZintroWidgetUnreadConversation: Equatable, Sendable {
    public let conversationId: String?
    public let unreadCount: Int
    public let latestMessageId: String?
    public let latestMessageAt: String?
    public let unreadMessageIds: [String]

    public init(
        conversationId: String? = nil,
        unreadCount: Int = 0,
        latestMessageId: String? = nil,
        latestMessageAt: String? = nil,
        unreadMessageIds: [String] = []
    ) {
        self.conversationId = conversationId
        self.unreadCount = unreadCount
        self.latestMessageId = latestMessageId
        self.latestMessageAt = latestMessageAt
        self.unreadMessageIds = unreadMessageIds
    }
}

public struct ZintroWidgetUnreadChangedPayload: Equatable, Sendable {
    public let totalUnreadCount: Int
    public let conversations: [ZintroWidgetUnreadConversation]
    public let reason: String?
    public let conversationId: String?
    public let updatedAt: String?

    public init(
        totalUnreadCount: Int = 0,
        conversations: [ZintroWidgetUnreadConversation] = [],
        reason: String? = nil,
        conversationId: String? = nil,
        updatedAt: String? = nil
    ) {
        self.totalUnreadCount = totalUnreadCount
        self.conversations = conversations
        self.reason = reason
        self.conversationId = conversationId
        self.updatedAt = updatedAt
    }
}

public struct ZintroWidgetTypingChangedPayload: Equatable, Sendable {
    public let typing: Bool
    public let conversationId: String?

    public init(typing: Bool = false, conversationId: String? = nil) {
        self.typing = typing
        self.conversationId = conversationId
    }
}

public struct ZintroWidgetConversationUpdatedPayload: Equatable, Sendable {
    public let conversationId: String?
    public let status: String?
    public let assignedAgent: String?
    public let assignedTo: String?
    public let reason: String?
    public let resolvedAt: String?
    public let archivedAt: String?

    public init(
        conversationId: String? = nil,
        status: String? = nil,
        assignedAgent: String? = nil,
        assignedTo: String? = nil,
        reason: String? = nil,
        resolvedAt: String? = nil,
        archivedAt: String? = nil
    ) {
        self.conversationId = conversationId
        self.status = status
        self.assignedAgent = assignedAgent
        self.assignedTo = assignedTo
        self.reason = reason
        self.resolvedAt = resolvedAt
        self.archivedAt = archivedAt
    }
}

public struct ZintroWidgetCallPayload: Equatable, Sendable {
    public let callId: String?
    public let conversationId: String?
    public let direction: String?
    public let phase: String
    public let reason: String?
    public let previousPhase: String?
    public let status: String?

    public init(
        callId: String? = nil,
        conversationId: String? = nil,
        direction: String? = nil,
        phase: String = "",
        reason: String? = nil,
        previousPhase: String? = nil,
        status: String? = nil
    ) {
        self.callId = callId
        self.conversationId = conversationId
        self.direction = direction
        self.phase = phase
        self.reason = reason
        self.previousPhase = previousPhase
        self.status = status
    }
}

public struct ZintroWidgetExternalLinkPayload: Equatable, Sendable {
    public let url: String?
    public let target: String?

    public init(url: String? = nil, target: String? = nil) {
        self.url = url
        self.target = target
    }
}

public struct ZintroWidgetSessionChangedPayload: Equatable, Sendable {
    public let status: String
    public let publicId: String?
    public let conversationId: String?

    public init(
        status: String = "",
        publicId: String? = nil,
        conversationId: String? = nil
    ) {
        self.status = status
        self.publicId = publicId
        self.conversationId = conversationId
    }
}

public struct ZintroWidgetConnectionStatePayload: Equatable, Sendable {
    public let state: String

    public init(state: String = "") {
        self.state = state
    }
}

public struct ZintroWidgetErrorPayload: Equatable, Sendable {
    public let code: String
    public let message: String
    public let scope: String
    public let retryable: Bool

    public init(
        code: String = "",
        message: String = "",
        scope: String = "widget",
        retryable: Bool = false
    ) {
        self.code = code
        self.message = message
        self.scope = scope
        self.retryable = retryable
    }
}

public struct ZintroWidgetPushPermissionPayload: Equatable, Sendable {
    public let status: String

    public init(status: String) {
        self.status = status
    }
}

public struct ZintroWidgetPushTokenPayload: Equatable, Sendable {
    public let provider: String?
    public let platform: String?
    public let registered: Bool
    public let environment: String?

    public init(
        provider: String? = nil,
        platform: String? = nil,
        registered: Bool = false,
        environment: String? = nil
    ) {
        self.provider = provider
        self.platform = platform
        self.registered = registered
        self.environment = environment
    }
}

public struct ZintroWidgetNotificationOpenedPayload: Equatable, Sendable {
    public let publicId: String?
    public let conversationId: String?
    public let messageId: String?

    public init(
        publicId: String? = nil,
        conversationId: String? = nil,
        messageId: String? = nil
    ) {
        self.publicId = publicId
        self.conversationId = conversationId
        self.messageId = messageId
    }
}

// MARK: - Events

/// Messages the widget page sends to its host.
public enum ZintroWidgetEvent: Equatable, Sendable {
    public static let readyType = "zintro-widget-ready"
    public static let minimizeType = "zintro-widget-minimize"
    public static let maximizeType = "zintro-widget-maximize"
    public static let configForbiddenType = "zintro-widget-config-forbidden"
    public static let eventEnvelopeType = "zintro-widget-event"
    public static let commandResultType = "zintro-widget-command-result"

    /// All catalog event names accepted in a `zintro-widget-event` envelope.
    public static let catalogEventNames: [String] = [
        "ready",
        "open",
        "minimize",
        "close",
        "maximize",
        "visibilityChanged",
        "configLoaded",
        "configChanged",
        "configForbidden",
        "messageReceived",
        "unreadChanged",
        "typingChanged",
        "conversationUpdated",
        "call",
        "externalLink",
        "sessionChanged",
        "connectionStateChanged",
        "error",
        "pushPermissionChanged",
        "pushTokenChanged",
        "notificationOpened",
    ]

    // Legacy events keep their original source-compatible cases.
    case ready
    case minimize
    case maximize
    case configForbidden(publicId: String?)

    // Catalog events.
    case open(ZintroWidgetOpenPayload)
    case close(ZintroWidgetClosePayload)
    case visibilityChanged(ZintroWidgetVisibilityPayload)
    case configLoaded(ZintroWidgetConfigLoadedPayload)
    case configChanged(ZintroWidgetConfigChangedPayload)
    case messageReceived(ZintroWidgetMessageReceivedPayload)
    case unreadChanged(ZintroWidgetUnreadChangedPayload)
    case typingChanged(ZintroWidgetTypingChangedPayload)
    case conversationUpdated(ZintroWidgetConversationUpdatedPayload)
    case call(ZintroWidgetCallPayload)
    case externalLink(ZintroWidgetExternalLinkPayload)
    case sessionChanged(ZintroWidgetSessionChangedPayload)
    case connectionStateChanged(ZintroWidgetConnectionStatePayload)
    case error(ZintroWidgetErrorPayload)
    case pushPermissionChanged(ZintroWidgetPushPermissionPayload)
    case pushTokenChanged(ZintroWidgetPushTokenPayload)
    case notificationOpened(ZintroWidgetNotificationOpenedPayload)

    /// Parses the legacy allow-listed types only; anything else is ignored
    /// rather than surfaced as an event.
    public init?(type: String, publicId: String? = nil) {
        switch type {
        case Self.readyType: self = .ready
        case Self.minimizeType: self = .minimize
        case Self.maximizeType: self = .maximize
        case Self.configForbiddenType:
            let trimmed = publicId?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            self = .configForbidden(publicId: trimmed.isEmpty ? nil : String(trimmed.prefix(200)))
        default: return nil
        }
    }

    /// Parses a versioned `zintro-widget-event` envelope.
    public init?(type: String, event: String, payload: [String: Any] = [:]) {
        guard type == Self.eventEnvelopeType else { return nil }
        guard let parsed = ZintroWidgetEvent(event: event, payload: payload) else { return nil }
        self = parsed
    }

    /// Parses a catalog event by name and payload. Legacy names map to their
    /// source-compatible legacy cases.
    public init?(event: String, payload: [String: Any] = [:]) {
        let p = ZintroWidgetPayloadReader(payload)
        switch event {
        case "ready":
            self = .ready
        case "minimize":
            self = .minimize
        case "maximize":
            self = .maximize
        case "configForbidden":
            self = .configForbidden(publicId: p.string("publicId", limit: 200))
        case "open":
            self = .open(
                ZintroWidgetOpenPayload(
                    reason: p.string("reason", limit: 120),
                    conversationId: p.string("conversationId", limit: 120)
                )
            )
        case "close":
            self = .close(ZintroWidgetClosePayload(reason: p.string("reason", limit: 120)))
        case "visibilityChanged":
            self = .visibilityChanged(
                ZintroWidgetVisibilityPayload(
                    visible: p.bool("visible") ?? false,
                    panelVisible: p.bool("panelVisible") ?? false,
                    minimized: p.bool("minimized") ?? false,
                    documentVisible: p.bool("documentVisible") ?? false,
                    appForeground: p.bool("appForeground") ?? false
                )
            )
        case "configLoaded":
            self = .configLoaded(
                ZintroWidgetConfigLoadedPayload(
                    publicId: p.string("publicId", limit: 200),
                    name: p.string("name", limit: 200),
                    panel: p.string("panel", limit: 60),
                    description: p.string("description", limit: 4000),
                    enabledLocales: p.stringArray("enabledLocales", limit: 50, itemLimit: 35),
                    unreadTotal: max(0, p.int("unreadTotal") ?? 0)
                )
            )
        case "configChanged":
            self = .configChanged(
                ZintroWidgetConfigChangedPayload(
                    publicId: p.string("publicId", limit: 200),
                    source: p.string("source", limit: 60),
                    name: p.string("name", limit: 200),
                    panel: p.string("panel", limit: 60)
                )
            )
        case "messageReceived":
            self = .messageReceived(
                ZintroWidgetMessageReceivedPayload(
                    publicId: p.string("publicId", limit: 200),
                    conversationId: p.string("conversationId", limit: 120),
                    messageId: p.string("messageId", limit: 120),
                    senderType: p.string("senderType", limit: 40),
                    createdAt: p.string("createdAt", limit: 120),
                    unreadCount: max(0, p.int("unreadCount") ?? 0),
                    totalUnreadCount: max(0, p.int("totalUnreadCount") ?? 0),
                    preview: p.string("preview", limit: 4000),
                    previewIncluded: p.bool("previewIncluded") ?? false
                )
            )
        case "unreadChanged":
            self = .unreadChanged(
                ZintroWidgetUnreadChangedPayload(
                    totalUnreadCount: max(0, p.int("totalUnreadCount") ?? 0),
                    conversations: p.unreadConversations(),
                    reason: p.string("reason", limit: 60),
                    conversationId: p.string("conversationId", limit: 120),
                    updatedAt: p.string("updatedAt", limit: 120)
                )
            )
        case "typingChanged":
            self = .typingChanged(
                ZintroWidgetTypingChangedPayload(
                    typing: p.bool("typing") ?? false,
                    conversationId: p.string("conversationId", limit: 120)
                )
            )
        case "conversationUpdated":
            self = .conversationUpdated(
                ZintroWidgetConversationUpdatedPayload(
                    conversationId: p.string("conversationId", limit: 120),
                    status: p.string("status", limit: 60),
                    assignedAgent: p.string("assignedAgent", limit: 120),
                    assignedTo: p.string("assignedTo", limit: 120),
                    reason: p.string("reason", limit: 120),
                    resolvedAt: p.string("resolvedAt", limit: 120),
                    archivedAt: p.string("archivedAt", limit: 120)
                )
            )
        case "call":
            self = .call(
                ZintroWidgetCallPayload(
                    callId: p.string("callId", limit: 120),
                    conversationId: p.string("conversationId", limit: 120),
                    direction: p.string("direction", limit: 40),
                    phase: p.string("phase", limit: 40) ?? "",
                    reason: p.string("reason", limit: 120),
                    previousPhase: p.string("previousPhase", limit: 40),
                    status: p.string("status", limit: 60)
                )
            )
        case "externalLink":
            self = .externalLink(
                ZintroWidgetExternalLinkPayload(
                    url: p.string("url", limit: 4000),
                    target: p.string("target", limit: 60)
                )
            )
        case "sessionChanged":
            self = .sessionChanged(
                ZintroWidgetSessionChangedPayload(
                    status: p.string("status", limit: 40) ?? "",
                    publicId: p.string("publicId", limit: 200),
                    conversationId: p.string("conversationId", limit: 120)
                )
            )
        case "connectionStateChanged":
            self = .connectionStateChanged(
                ZintroWidgetConnectionStatePayload(state: p.string("state", limit: 40) ?? "")
            )
        case "error":
            self = .error(
                ZintroWidgetErrorPayload(
                    code: p.string("code", limit: 80) ?? "",
                    message: p.string("message", limit: 500) ?? "",
                    scope: p.string("scope", limit: 60) ?? "widget",
                    retryable: p.bool("retryable") ?? false
                )
            )
        case "pushPermissionChanged":
            self = .pushPermissionChanged(
                ZintroWidgetPushPermissionPayload(status: p.string("status", limit: 40) ?? "unsupported")
            )
        case "pushTokenChanged":
            self = .pushTokenChanged(
                ZintroWidgetPushTokenPayload(
                    provider: p.string("provider", limit: 32),
                    platform: p.string("platform", limit: 32),
                    registered: p.bool("registered") ?? false,
                    environment: p.string("environment", limit: 32)
                )
            )
        case "notificationOpened":
            self = .notificationOpened(
                ZintroWidgetNotificationOpenedPayload(
                    publicId: p.string("publicId", limit: 200),
                    conversationId: p.string("conversationId", limit: 120),
                    messageId: p.string("messageId", limit: 120)
                )
            )
        default:
            return nil
        }
    }

    /// Catalog event name (`ready`, `unreadChanged`, ...).
    public var name: String {
        switch self {
        case .ready: return "ready"
        case .minimize: return "minimize"
        case .maximize: return "maximize"
        case .configForbidden: return "configForbidden"
        case .open: return "open"
        case .close: return "close"
        case .visibilityChanged: return "visibilityChanged"
        case .configLoaded: return "configLoaded"
        case .configChanged: return "configChanged"
        case .messageReceived: return "messageReceived"
        case .unreadChanged: return "unreadChanged"
        case .typingChanged: return "typingChanged"
        case .conversationUpdated: return "conversationUpdated"
        case .call: return "call"
        case .externalLink: return "externalLink"
        case .sessionChanged: return "sessionChanged"
        case .connectionStateChanged: return "connectionStateChanged"
        case .error: return "error"
        case .pushPermissionChanged: return "pushPermissionChanged"
        case .pushTokenChanged: return "pushTokenChanged"
        case .notificationOpened: return "notificationOpened"
        }
    }

    public var eventName: String { name }
    public var catalogName: String { name }

    /// Legacy flag: only the original four events map to `widgetEvent`.
    public var isLegacyWidgetEvent: Bool {
        switch self {
        case .ready, .minimize, .maximize, .configForbidden:
            return true
        default:
            return false
        }
    }

    public var publicId: String? {
        switch self {
        case let .configForbidden(publicId):
            return publicId
        case let .configLoaded(payload):
            return payload.publicId
        case let .configChanged(payload):
            return payload.publicId
        case let .messageReceived(payload):
            return payload.publicId
        case let .sessionChanged(payload):
            return payload.publicId
        case let .notificationOpened(payload):
            return payload.publicId
        default:
            return nil
        }
    }

    /// JSON-compatible payload for catalog listeners. Legacy cases expose the
    /// payload shape of their catalog event.
    public var payload: [String: Any] {
        switch self {
        case .ready, .minimize, .maximize:
            return [:]
        case let .configForbidden(publicId):
            return ["publicId": publicId ?? NSNull()]
        case let .open(payload):
            return [
                "reason": payload.reason ?? NSNull(),
                "conversationId": payload.conversationId ?? NSNull(),
            ]
        case let .close(payload):
            return ["reason": payload.reason ?? NSNull()]
        case let .visibilityChanged(payload):
            return [
                "visible": payload.visible,
                "panelVisible": payload.panelVisible,
                "minimized": payload.minimized,
                "documentVisible": payload.documentVisible,
                "appForeground": payload.appForeground,
            ]
        case let .configLoaded(payload):
            return [
                "publicId": payload.publicId ?? NSNull(),
                "name": payload.name ?? NSNull(),
                "panel": payload.panel ?? NSNull(),
                "description": payload.description ?? NSNull(),
                "enabledLocales": payload.enabledLocales,
                "unreadTotal": payload.unreadTotal,
            ]
        case let .configChanged(payload):
            return [
                "publicId": payload.publicId ?? NSNull(),
                "source": payload.source ?? NSNull(),
                "name": payload.name ?? NSNull(),
                "panel": payload.panel ?? NSNull(),
            ]
        case let .messageReceived(payload):
            return [
                "publicId": payload.publicId ?? NSNull(),
                "conversationId": payload.conversationId ?? NSNull(),
                "messageId": payload.messageId ?? NSNull(),
                "senderType": payload.senderType ?? NSNull(),
                "createdAt": payload.createdAt ?? NSNull(),
                "unreadCount": payload.unreadCount,
                "totalUnreadCount": payload.totalUnreadCount,
                "preview": payload.preview ?? NSNull(),
                "previewIncluded": payload.previewIncluded,
            ]
        case let .unreadChanged(payload):
            return [
                "totalUnreadCount": payload.totalUnreadCount,
                "conversations": payload.conversations.map { conversation in
                    [
                        "conversationId": conversation.conversationId ?? NSNull(),
                        "unreadCount": conversation.unreadCount,
                        "latestMessageId": conversation.latestMessageId ?? NSNull(),
                        "latestMessageAt": conversation.latestMessageAt ?? NSNull(),
                        "unreadMessageIds": conversation.unreadMessageIds,
                    ] as [String: Any]
                },
                "reason": payload.reason ?? NSNull(),
                "conversationId": payload.conversationId ?? NSNull(),
                "updatedAt": payload.updatedAt ?? NSNull(),
            ]
        case let .typingChanged(payload):
            return [
                "typing": payload.typing,
                "conversationId": payload.conversationId ?? NSNull(),
            ]
        case let .conversationUpdated(payload):
            return [
                "conversationId": payload.conversationId ?? NSNull(),
                "status": payload.status ?? NSNull(),
                "assignedAgent": payload.assignedAgent ?? NSNull(),
                "assignedTo": payload.assignedTo ?? NSNull(),
                "reason": payload.reason ?? NSNull(),
                "resolvedAt": payload.resolvedAt ?? NSNull(),
                "archivedAt": payload.archivedAt ?? NSNull(),
            ]
        case let .call(payload):
            return [
                "callId": payload.callId ?? NSNull(),
                "conversationId": payload.conversationId ?? NSNull(),
                "direction": payload.direction ?? NSNull(),
                "phase": payload.phase,
                "reason": payload.reason ?? NSNull(),
                "previousPhase": payload.previousPhase ?? NSNull(),
                "status": payload.status ?? NSNull(),
            ]
        case let .externalLink(payload):
            return [
                "url": payload.url ?? NSNull(),
                "target": payload.target ?? NSNull(),
            ]
        case let .sessionChanged(payload):
            return [
                "status": payload.status,
                "publicId": payload.publicId ?? NSNull(),
                "conversationId": payload.conversationId ?? NSNull(),
            ]
        case let .connectionStateChanged(payload):
            return ["state": payload.state]
        case let .error(payload):
            return [
                "code": payload.code,
                "message": payload.message,
                "scope": payload.scope,
                "retryable": payload.retryable,
            ]
        case let .pushPermissionChanged(payload):
            return ["status": payload.status]
        case let .pushTokenChanged(payload):
            return [
                "provider": payload.provider ?? NSNull(),
                "platform": payload.platform ?? NSNull(),
                "registered": payload.registered,
                "environment": payload.environment ?? NSNull(),
            ]
        case let .notificationOpened(payload):
            return [
                "publicId": payload.publicId ?? NSNull(),
                "conversationId": payload.conversationId ?? NSNull(),
                "messageId": payload.messageId ?? NSNull(),
            ]
        }
    }
}

// MARK: - Command result / host command models

public struct ZintroWidgetCommandError: Error, Equatable, Sendable {
    public let code: String
    public let message: String
    public let retryable: Bool
    public let scope: String

    public init(code: String, message: String, retryable: Bool = false, scope: String = "widget") {
        self.code = String(code.prefix(80))
        self.message = String(message.prefix(500))
        self.retryable = retryable
        self.scope = String(scope.prefix(60))
    }
}

public struct ZintroWidgetCommandResponse {
    public let id: String
    public let ok: Bool
    public let result: Any?
    public let error: ZintroWidgetCommandError?

    public init?(data: [String: Any]) {
        guard data["type"] as? String == ZintroWidgetEvent.commandResultType else { return nil }
        guard let id = data["id"] as? String, !id.isEmpty, id.count <= 120 else { return nil }
        guard let ok = data["ok"] as? Bool else { return nil }
        self.id = id
        self.ok = ok
        if ok {
            self.result = data["result"]
            self.error = nil
        } else {
            self.result = nil
            let rawError = data["error"] as? [String: Any] ?? [:]
            self.error = ZintroWidgetCommandError(
                code: rawError["code"] as? String ?? "widget_error",
                message: rawError["message"] as? String ?? "Widget command failed",
                retryable: rawError["retryable"] as? Bool ?? false,
                scope: rawError["scope"] as? String ?? "widget"
            )
        }
    }
}

public enum ZintroWidgetHostCommandName: String, CaseIterable, Equatable, Sendable {
    case getUnread
    case markRead
    case openConversation
    case getState
    case requestPushPermission
    case getPushPermission
    case registerPushToken
    case unregisterPushToken
}

public struct ZintroWidgetHostCommand {
    public let id: String
    public let command: ZintroWidgetHostCommandName
    public let args: [String: Any]

    public init(
        id: String,
        command: ZintroWidgetHostCommandName,
        args: [String: Any] = [:]
    ) {
        self.id = String(id.prefix(120))
        self.command = command
        self.args = args
    }

    public var payload: [String: Any] {
        [
            "type": "zintro-widget-command",
            "id": id,
            "command": command.rawValue,
            "args": args,
        ]
    }
}

private struct ZintroWidgetPayloadReader {
    let payload: [String: Any]

    init(_ payload: [String: Any]) {
        self.payload = payload
    }

    func string(_ key: String, limit: Int = 4000) -> String? {
        guard let value = payload[key] as? String else { return nil }
        return String(value.prefix(limit))
    }

    func int(_ key: String) -> Int? {
        if let value = payload[key] as? Int { return value }
        if let value = payload[key] as? NSNumber { return value.intValue }
        if let value = payload[key] as? Double, value.isFinite { return Int(value) }
        return nil
    }

    func bool(_ key: String) -> Bool? {
        if let value = payload[key] as? Bool { return value }
        if let value = payload[key] as? NSNumber { return value.boolValue }
        return nil
    }

    func stringArray(_ key: String, limit: Int, itemLimit: Int) -> [String] {
        guard let raw = payload[key] as? [Any] else { return [] }
        return raw.prefix(limit).compactMap { entry in
            guard let value = entry as? String else { return nil }
            return String(value.prefix(itemLimit))
        }
    }

    func unreadConversations() -> [ZintroWidgetUnreadConversation] {
        guard let raw = payload["conversations"] as? [Any] else { return [] }
        return raw.prefix(50).compactMap { entry in
            guard let item = entry as? [String: Any] else { return nil }
            let reader = ZintroWidgetPayloadReader(item)
            return ZintroWidgetUnreadConversation(
                conversationId: reader.string("conversationId", limit: 120),
                unreadCount: max(0, reader.int("unreadCount") ?? 0),
                latestMessageId: reader.string("latestMessageId", limit: 120),
                latestMessageAt: reader.string("latestMessageAt", limit: 120),
                unreadMessageIds: reader.stringArray("unreadMessageIds", limit: 100, itemLimit: 120)
            )
        }
    }
}

// MARK: - Legacy commands

/// Commands the native host sends into the widget page.
public enum ZintroWidgetCommand: Equatable, Sendable {
    case open
    case close
    case prefill(
        prefill: [String: String],
        themeColor: String?,
        themeColorEnd: String?,
        pagePath: String?
    )
    case safeArea(top: Int, bottom: Int, keyboardOpen: Bool)
    case appForeground(Bool)

    public var payload: [String: Any] {
        switch self {
        case .open:
            return ["type": "zintro-widget-open"]
        case .close:
            return ["type": "zintro-widget-close"]
        case let .prefill(prefill, themeColor, themeColorEnd, pagePath):
            var payload: [String: Any] = [
                "type": "zintro-widget-prefill",
                "prefill": Self.sanitizedPrefill(prefill),
            ]
            if let themeColor, let themeColorEnd {
                payload["themeColor"] = String(themeColor.prefix(64))
                payload["themeColorEnd"] = String(themeColorEnd.prefix(64))
            }
            if let pagePath {
                payload["pagePath"] = String(pagePath.prefix(300))
            }
            return payload
        case let .safeArea(top, bottom, keyboardOpen):
            return [
                "type": "zintro-widget-safe-area",
                "safeTop": min(500, max(0, top)),
                "safeBottom": min(500, max(0, bottom)),
                "keyboardOpen": keyboardOpen,
            ]
        case let .appForeground(foreground):
            return [
                "type": "zintro-widget-app-foreground",
                "foreground": foreground,
            ]
        }
    }

    /// Commands can be built directly, so cap values here as well as in the
    /// configuration: everything lands in a JS string evaluated by the WebView.
    static func sanitizedPrefill(_ prefill: [String: String]) -> [String: String] {
        var sanitized: [String: String] = [:]
        for (key, value) in prefill {
            let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedKey.isEmpty, !trimmedValue.isEmpty else { continue }
            guard trimmedKey.count <= 64, trimmedValue.count <= 500 else { continue }
            guard sanitized.count < 32 else { break }
            sanitized[String(trimmedKey)] = String(trimmedValue)
        }
        return sanitized
    }
}

/// Serializes host commands into JavaScript that the injected shim understands.
public enum ZintroWidgetJavaScript {
    public static func command(_ command: ZintroWidgetCommand) -> String? {
        serialize(command.payload)
    }

    public static func hostCommand(_ command: ZintroWidgetHostCommand) -> String? {
        serialize(command.payload)
    }

    public static func hostCommand(
        id: String,
        command: ZintroWidgetHostCommandName,
        args: [String: Any] = [:]
    ) -> String? {
        serialize(ZintroWidgetHostCommand(id: id, command: command, args: args).payload)
    }

    private static func serialize(_ payload: [String: Any]) -> String? {
        guard
            JSONSerialization.isValidJSONObject(payload),
            let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
            let json = String(data: data, encoding: .utf8)
        else {
            return nil
        }
        return "window.__zintroNativeReceive(\(escape(json)));"
    }

    /// JSON is valid JavaScript except for the two Unicode line separators.
    static func escape(_ json: String) -> String {
        json
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }
}
