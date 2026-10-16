//
// SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//

import UIKit

/// One file of a group that has no preview, shown as a row with its name.
class GroupedFileRowView: UIView {

    static let cardPadding = 8.0

    private lazy var iconImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        return imageView
    }()

    private lazy var nameLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .body)
        label.lineBreakMode = .byTruncatingMiddle
        return label
    }()

    private lazy var detailLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = .secondaryLabel
        return label
    }()

    /// Shown while the file is downloading, with its progress once the download reports one
    private lazy var downloadIndicator: NCActivityIndicator = {
        let indicator = NCActivityIndicator(frame: .init(x: 0, y: 0, width: 20, height: 20))
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.radius = 6
        indicator.strokeWidth = 1.5
        indicator.color = .secondaryLabel
        indicator.isHidden = true
        return indicator
    }()

    /// Replaces the indicator of a pending upload with a clock while it waits for its retry, a checkmark once uploaded
    private lazy var stateImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.tintColor = .secondaryLabel
        imageView.contentMode = .scaleAspectFit
        imageView.isHidden = true
        return imageView
    }()

    private var fileParameter: NCMessageFileParameter?
    private var uploadJobId: String?

    /// Starts playing the audio file of this row, set by the view that shows the row
    var onPlay: (() -> Void)?
    private var audioKey: ChatAudioKey?

    private static let timeFormatter: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.zeroFormattingBehavior = .pad
        return formatter
    }()

    /// Takes the place of the file icon for audio files
    private lazy var playButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.tintColor = .label
        button.setPreferredSymbolConfiguration(UIImage.SymbolConfiguration(pointSize: 28), forImageIn: .normal)
        button.isHidden = true
        button.addAction(for: .touchUpInside) { [weak self] in
            self?.playButtonPressed()
        }
        return button
    }()

    /// Marks the audio file that is currently in the player
    private lazy var playingIndicator: UIImageView = {
        let imageView = UIImageView(image: UIImage(systemName: "speaker.wave.2.fill"))
        imageView.tintColor = NCAppBranding.elementColor()
        imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .footnote)
        imageView.setContentHuggingPriority(.required, for: .horizontal)
        imageView.isHidden = true
        return imageView
    }()

    private lazy var playbackProgressView: UIProgressView = {
        let progressView = UIProgressView(progressViewStyle: .bar)
        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.trackTintColor = .clear
        progressView.progressTintColor = NCAppBranding.elementColor()
        progressView.isHidden = true
        return progressView
    }()

    private lazy var nameStackView: UIStackView = {
        let stackView = UIStackView(arrangedSubviews: [self.playingIndicator, self.nameLabel])
        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.spacing = 4
        return stackView
    }()

    private lazy var labelStackView: UIStackView = {
        let stackView = UIStackView(arrangedSubviews: [self.nameStackView, self.detailLabel])
        stackView.axis = .vertical
        stackView.alignment = .leading
        stackView.translatesAutoresizingMaskIntoConstraints = false
        return stackView
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.setupRowView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.setupRowView()
    }

    private var maximumWidthConstraint: NSLayoutConstraint?

    private func setupRowView() {
        self.translatesAutoresizingMaskIntoConstraints = false

        self.backgroundColor = chatBubbleCardFill
        self.layer.cornerRadius = chatBubbleCardCornerRadius
        self.layer.masksToBounds = true

        self.addSubview(self.iconImageView)
        self.addSubview(self.labelStackView)
        self.addSubview(self.downloadIndicator)
        self.addSubview(self.stateImageView)
        self.addSubview(self.playButton)
        self.addSubview(self.playbackProgressView)

        let rowHeight = GroupedFilePreviewView.fileRowHeight
        let iconSize = UIFont.preferredFont(forTextStyle: .body).lineHeight + UIFont.preferredFont(forTextStyle: .footnote).lineHeight

        let maximumWidthConstraint = self.widthAnchor.constraint(lessThanOrEqualToConstant: 0)
        self.maximumWidthConstraint = maximumWidthConstraint

        NSLayoutConstraint.activate([
            self.heightAnchor.constraint(equalToConstant: rowHeight),

            self.iconImageView.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: GroupedFileRowView.cardPadding),
            self.iconImageView.centerYAnchor.constraint(equalTo: self.centerYAnchor),
            self.iconImageView.widthAnchor.constraint(equalToConstant: iconSize),
            self.iconImageView.heightAnchor.constraint(equalToConstant: iconSize),

            self.labelStackView.leadingAnchor.constraint(equalTo: self.iconImageView.trailingAnchor, constant: 8),
            self.labelStackView.trailingAnchor.constraint(equalTo: self.downloadIndicator.leadingAnchor, constant: -8),
            self.labelStackView.centerYAnchor.constraint(equalTo: self.centerYAnchor),

            self.downloadIndicator.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -GroupedFileRowView.cardPadding),
            self.downloadIndicator.centerYAnchor.constraint(equalTo: self.centerYAnchor),
            self.downloadIndicator.widthAnchor.constraint(equalToConstant: 20),
            self.downloadIndicator.heightAnchor.constraint(equalToConstant: 20),

            self.stateImageView.centerXAnchor.constraint(equalTo: self.downloadIndicator.centerXAnchor),
            self.stateImageView.centerYAnchor.constraint(equalTo: self.downloadIndicator.centerYAnchor),
            self.stateImageView.widthAnchor.constraint(equalToConstant: 18),
            self.stateImageView.heightAnchor.constraint(equalToConstant: 18),

            self.playButton.centerXAnchor.constraint(equalTo: self.iconImageView.centerXAnchor),
            self.playButton.centerYAnchor.constraint(equalTo: self.iconImageView.centerYAnchor),
            self.playButton.widthAnchor.constraint(equalToConstant: 44),
            self.playButton.heightAnchor.constraint(equalToConstant: 44),

            self.playbackProgressView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.playbackProgressView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
            self.playbackProgressView.bottomAnchor.constraint(equalTo: self.bottomAnchor)
        ])

        NotificationCenter.default.addObserver(self, selector: #selector(audioPlayerDidChange), name: .ChatAudioPlayerStateDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(audioPlayerDidChange), name: .ChatAudioPlayerProgressDidChange, object: nil)
    }

    func setup(with message: NCChatMessage, maximumWidth: CGFloat) {
        guard let file = message.file() else { return }

        self.maximumWidthConstraint?.constant = maximumWidth
        self.maximumWidthConstraint?.isActive = maximumWidth > 0

        self.fileParameter = file
        self.uploadJobId = message.backgroundUploadJobId

        if let uploadState = message.backgroundUploadState, uploadState != .failed {
            if let symbolName = uploadState.symbolName {
                self.showStateImage(named: symbolName)
            } else {
                self.showDownload(withProgress: message.backgroundUploadProgress)
            }
        } else if let fileStatus = file.fileStatus, fileStatus.isDownloading {
            self.showDownload(withProgress: fileStatus.canReportProgress ? Float(fileStatus.downloadProgress) : 0)
        }

        self.iconImageView.image = UIImage(named: NCUtils.previewImage(forMimeType: file.mimetype))
        self.nameLabel.text = file.name
        self.detailLabel.text = file.shortDescription

        self.accessibilityLabel = [file.name, file.shortDescription].compactMap { $0 }.joined(separator: ", ")
        self.accessibilityTraits = .button
        self.isAccessibilityElement = true

        let isPlayableAudio = message.chatAudioKind == .audioFile && message.backgroundUploadState == nil
        self.audioKey = isPlayableAudio ? message.chatAudioKey(accountId: message.accountId ?? "") : nil
        self.iconImageView.isHidden = isPlayableAudio
        self.playButton.isHidden = !isPlayableAudio
        self.updateAudioState()
    }

    // MARK: - Audio

    @objc private func audioPlayerDidChange() {
        guard self.audioKey != nil else { return }
        self.updateAudioState()
    }

    private func playButtonPressed() {
        let player = ChatAudioPlayer.shared

        if player.isCurrent(self.audioKey) {
            player.togglePlayPause()
        } else {
            self.onPlay?()
        }
    }

    private func updateAudioState() {
        guard let audioKey = self.audioKey, let file = self.fileParameter else {
            self.showAsCurrentAudio(false)
            return
        }

        let state = ChatAudioPlayer.shared.messageState(for: audioKey)
        let isPlaying = state.isCurrent && state.isPlaying

        self.playButton.setImage(UIImage(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill"), for: .normal)
        self.playButton.accessibilityLabel = isPlaying ? NSLocalizedString("Pause", comment: "") : NSLocalizedString("Play", comment: "")
        self.showAsCurrentAudio(state.isCurrent, playing: isPlaying)

        if state.isCurrent {
            let position = GroupedFileRowView.timeFormatter.string(from: state.position) ?? "0:00"
            let duration = state.duration > 0 ? GroupedFileRowView.timeFormatter.string(from: state.duration) : nil
            self.detailLabel.text = [position, duration].compactMap { $0 }.joined(separator: " / ")
            self.playbackProgressView.progress = state.duration > 0 ? Float(state.position / state.duration) : 0
        } else {
            self.detailLabel.text = file.shortDescription
        }

        let action = UIAccessibilityCustomAction(name: self.playButton.accessibilityLabel ?? "") { [weak self] _ in
            self?.playButtonPressed()
            return true
        }
        self.accessibilityCustomActions = [action]
    }

    private func showAsCurrentAudio(_ isCurrent: Bool, playing: Bool = false) {
        self.backgroundColor = isCurrent ? NCAppBranding.elementColor().withAlphaComponent(0.2) : chatBubbleCardFill
        self.playbackProgressView.isHidden = !isCurrent
        self.playingIndicator.isHidden = !isCurrent

        if #available(iOS 17.0, *) {
            if playing {
                self.playingIndicator.addSymbolEffect(.variableColor.iterative)
            } else {
                self.playingIndicator.removeAllSymbolEffects()
            }
        }
    }

    func updateDownloadStatus(from notification: Notification) {
        guard let fileParameter = self.fileParameter,
              let status = NCChatFileStatus.getStatus(from: notification, for: fileParameter)
        else { return }

        if status.isDownloading {
            self.showDownload(withProgress: status.canReportProgress ? Float(status.downloadProgress) : 0)
        } else {
            self.hideDownload()
        }
    }

    func updateUploadProgress(_ progress: Float, forJobId jobId: String) {
        guard self.uploadJobId == jobId else { return }

        self.showDownload(withProgress: progress)
    }

    private func showStateImage(named systemName: String) {
        self.hideDownload()
        self.stateImageView.image = UIImage(systemName: systemName)
        self.stateImageView.isHidden = false
    }

    private func showDownload(withProgress progress: Float) {
        self.stateImageView.isHidden = true
        self.downloadIndicator.isHidden = false

        if progress > 0 {
            self.downloadIndicator.indicatorMode = .determinate
            self.downloadIndicator.setProgress(progress, animated: true)
        } else {
            self.downloadIndicator.indicatorMode = .indeterminate
        }

        self.downloadIndicator.startAnimating()
    }

    private func hideDownload() {
        self.downloadIndicator.stopAnimating()
        self.downloadIndicator.isHidden = true
    }
}
