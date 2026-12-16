import UIKit

final class KeyboardViewController: UIInputViewController {
    private struct IncomingRequest: Decodable {
        let id: String
        let text: String
        let returnToPrevious: Bool
        let createdAt: Double
        let expiresAt: Double
    }

    private var appearance = 0
    private var appeared = false
    private var visible: Bool { appeared && viewIfLoaded?.window != nil }

    private static let baseURL = "http://127.0.0.1:47821"
    private let dot = UIView()
    private static let idle = UIColor(red: 167/255, green: 125/255, blue: 1, alpha: 1)
    private static let green = UIColor(red: 49/255, green: 198/255, blue: 107/255, alpha: 1)
    private let statusLabel = UILabel()
    private let switchButton = UIButton(type: .system)
    private var pollTimer: Timer?
    private var inFlight = false
    private var handledIDs = Set<String>()

    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 1.2
        cfg.timeoutIntervalForResource = 2.0
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.httpShouldSetCookies = false
        cfg.connectionProxyDictionary = [:]
        return URLSession(configuration: cfg)
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        updateAccessBanner()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        appeared = true
        startPolling()
        updateAccessBanner()
        pollNow()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        appeared = false
        appearance += 1
        inFlight = false
        stopPolling()
    }

    deinit {
        pollTimer?.invalidate()
    }

    // MARK: - Compact UI

    private func buildUI() {
        guard let root = view else { return }
        root.backgroundColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(white: 18/255, alpha: 1)
                : UIColor(red: 228/255, green: 228/255, blue: 225/255, alpha: 1)
        }

        let container = UIStackView()
        container.axis = .horizontal
        container.alignment = .center
        container.spacing = 12
        container.translatesAutoresizingMaskIntoConstraints = false

        let badge = UILabel()
        badge.text = "musedive"
        badge.accessibilityLabel = "MuseDive"
        badge.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .monospacedSystemFont(ofSize: 13, weight: .semibold))
        badge.adjustsFontForContentSizeCategory = true
        badge.isHidden = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        badge.textColor = .label
        badge.setContentHuggingPriority(.required, for: .horizontal)

        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = .label
        statusLabel.numberOfLines = 0
        statusLabel.adjustsFontSizeToFitWidth = true
        statusLabel.minimumScaleFactor = 0.75
        statusLabel.text = String(localized: "Waiting for Muse to type")

        var config = UIButton.Configuration.tinted()
        config.image = UIImage(systemName: "globe")
        config.cornerStyle = .fixed
        config.background.cornerRadius = 10
        config.baseForegroundColor = .label
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        switchButton.configuration = config
        switchButton.accessibilityLabel = String(localized: "Next keyboard")
        switchButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        switchButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        switchButton.setContentHuggingPriority(.required, for: .horizontal)
        switchButton.addTarget(self, action: #selector(handleSwitchKeyboard), for: .touchUpInside)

        dot.layer.cornerRadius = 4
        dot.backgroundColor = .systemGray3
        dot.widthAnchor.constraint(equalToConstant: 8).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 8).isActive = true
        container.addArrangedSubview(dot)
        container.addArrangedSubview(badge)
        container.setCustomSpacing(5, after: dot)
        container.addArrangedSubview(statusLabel)
        container.addArrangedSubview(switchButton)
        root.addSubview(container)

        let heightConstraint = root.heightAnchor.constraint(equalToConstant: 64)
        heightConstraint.priority = .defaultLow
        NSLayoutConstraint.activate([
            heightConstraint,
            container.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            container.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            container.topAnchor.constraint(equalTo: root.topAnchor, constant: 10),
            container.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -10),
        ])
    }

    private func updateAccessBanner() {
        if !hasFullAccess {
            dot.backgroundColor = .systemOrange
            // The path is in the language the Settings app shows, which may differ from this keyboard's.
            let path = (Locale.preferredLanguages.first?.hasPrefix("ja") ?? false)
                ? "設定 › 一般 › キーボード › キーボード" : "Settings › General › Keyboard › Keyboards"
            statusLabel.text = String(localized: "Full Access is off (allow it in \(path))")
        }
        // Orange text this small is too faint on the bar; the dot carries the warning.
        statusLabel.textColor = .label
    }

    @objc private func handleSwitchKeyboard() {
        advanceToNextInputMode()
    }

    // MARK: - Loopback IPC

    private func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.10, repeats: true) { [weak self] _ in
            self?.pollNow()
        }
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func pollNow() {
        guard visible, hasFullAccess, !inFlight else { return }
        guard let url = URL(string: Self.baseURL + "/next") else { return }
        inFlight = true

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 1.0

        let generation = appearance
        session.dataTask(with: req) { [self] data, response, error in
            DispatchQueue.main.async {
                // /next transfers ownership even if the keyboard disappears during the GET.
                guard generation == self.appearance else {
                    if (response as? HTTPURLResponse)?.statusCode == 200, let data,
                       let item = try? JSONDecoder().decode(IncomingRequest.self, from: data) {
                        self.sendAck(item, inserted: false)
                    }
                    return
                }
                self.inFlight = false
                guard let http = response as? HTTPURLResponse else {
                    self.dot.backgroundColor = .systemOrange
                    if error != nil {
                        self.statusLabel.text = String(localized: "The app is not waiting")
                    } else {
                        self.statusLabel.text = String(localized: "Press “Prepare and wait” in the app to use it")
                    }
                    return
                }
                if http.statusCode == 204 {
                    self.dot.backgroundColor = Self.idle
                    self.statusLabel.text = String(localized: "Connected. Waiting for Muse to type")
                    return
                }
                guard http.statusCode == 200,
                      let data,
                      let item = try? JSONDecoder().decode(IncomingRequest.self, from: data) else {
                    self.dot.backgroundColor = .systemOrange
                    self.statusLabel.text = String(localized: "Cannot connect")
                    return
                }
                self.apply(item)
            }
        }.resume()
    }

    private func apply(_ item: IncomingRequest) {
        guard !handledIDs.contains(item.id) else { return }
        if handledIDs.count >= 32 { handledIDs.removeAll() }
        handledIDs.insert(item.id)
        guard visible, Date().timeIntervalSince1970 < item.expiresAt else {
            sendAck(item, inserted: false)
            return
        }

        inFlight = true
        let generation = appearance
        let document = textDocumentProxy.documentIdentifier
        let before = textDocumentProxy.documentContextBeforeInput
        let hasText = textDocumentProxy.hasText
        textDocumentProxy.insertText(item.text)
        // Hosts publish context asynchronously. Deadlines are relative to insertion to cap the wait at 1 s.
        let start = DispatchTime.now()
        let delays = [0.10, 0.25, 0.50, 1.0]
        func check(_ index: Int) {
            DispatchQueue.main.asyncAfter(deadline: start + delays[index]) { [self] in
                let current = visible && generation == appearance && textDocumentProxy.documentIdentifier == document
                let inserted = current ? TypingEvidence.inserted(item.text, before: before, hasText: hasText,
                    after: textDocumentProxy.documentContextBeforeInput) : nil
                if current, inserted == nil, index + 1 < delays.count {
                    check(index + 1)
                    return
                }
                sendAck(item, inserted: inserted)
                if visible && item.returnToPrevious {
                    // Polling goes on: the app takes polls that do not stop as the sign that iOS kept this keyboard.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                        guard let self, self.visible else { return }
                        self.advanceToNextInputMode()
                    }
                }
                guard generation == appearance else { return }
                inFlight = false
                dot.backgroundColor = inserted == true ? Self.green : .systemOrange
                statusLabel.text = inserted == true ? String(localized: "Typed") : String(localized: "Could not confirm the typing")
            }
        }
        check(0)
    }

    private func sendAck(_ item: IncomingRequest, inserted: Bool?) {
        let ack: [String: Any] = [
            "id": item.id, "ok": inserted == true, "inserted": inserted as Any? ?? NSNull(),
            "insertedLength": inserted == true ? item.text.count : 0, "at": Date().timeIntervalSince1970
        ]
        guard let url = URL(string: Self.baseURL + "/ack"),
              let body = try? JSONSerialization.data(withJSONObject: ack) else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 1.0
        session.dataTask(with: req) { _, _, _ in }.resume()
    }
}
