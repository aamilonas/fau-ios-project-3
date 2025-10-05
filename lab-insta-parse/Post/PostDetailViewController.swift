//
//  PostDetailViewController.swift
//  lab-insta-parse
//
//  Created by Angelo Milonas on 10/5/25.
//

import UIKit
import ParseSwift
import AlamofireImage
import Alamofire



final class PostDetailViewController: UIViewController {

    // set before showing this screen
    var post: Post!

    // Header outlets
    @IBOutlet weak var postImageView: UIImageView!
    @IBOutlet weak var usernameLabel: UILabel!
    @IBOutlet weak var dateLabel: UILabel!
    @IBOutlet weak var locationLabel: UILabel!
    @IBOutlet weak var captionLabel: UILabel!

    // Comments + input
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var commentTextField: UITextField!
    @IBOutlet weak var sendButton: UIButton!
    @IBOutlet weak var bottomBarBottomConstraint: NSLayoutConstraint! // pin bottom bar to safe area bottom

    private var comments: [Comment] = [] {
        didSet { tableView.reloadData() }
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        tableView.dataSource = self
        tableView.keyboardDismissMode = .interactive
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56

        // fill header with post data
        if let u = post.user { usernameLabel.text = u.username }
        captionLabel.text = post.caption
        if let d = post.createdAt {
            dateLabel.text = DateFormatter.postFormatter.string(from: d)
        }
        if let place = post.placeName, !place.isEmpty {
            locationLabel.text = "📍 \(place)"
            locationLabel.isHidden = false
        } else if let geo = post.location {
            locationLabel.text = "📍 \(String(format: "%.4f", geo.latitude)), \(String(format: "%.4f", geo.longitude))"
            locationLabel.isHidden = false
        } else {
            locationLabel.isHidden = true
        }
        if let url = post.imageFile?.url {
            AF.request(url).responseImage { [weak self] res in
                if case .success(let img) = res.result { self?.postImageView.image = img }
            }
        }

        // keyboard move up/down bottom bar
        NotificationCenter.default.addObserver(self,
            selector: #selector(kbWillChange(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil)

        fetchComments()
        updateSendEnabled()
        commentTextField.addTarget(self, action: #selector(textChanged), for: .editingChanged)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func textChanged() { updateSendEnabled() }

    private func updateSendEnabled() {
        let hasText = !(commentTextField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        sendButton.isEnabled = hasText
    }

    @objc private func kbWillChange(_ note: Notification) {
        guard
            let userInfo = note.userInfo,
            let endFrame = (userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue,
            let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval,
            let curveRaw = userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt
        else { return }

        // convert kb frame to this view’s coordinate space
        let kbInView = view.convert(endFrame, from: nil)
        let overlap = max(0, view.bounds.maxY - kbInView.minY) // how much keyboard covers bottom
        bottomBarBottomConstraint.constant = -overlap

        UIView.animate(withDuration: duration,
                       delay: 0,
                       options: UIView.AnimationOptions(rawValue: curveRaw << 16),
                       animations: { self.view.layoutIfNeeded() },
                       completion: nil)
    }

    private func fetchComments() {
        // load comments belonging to this post, oldest → newest
        Comment.query()
            .include("user")
            .where("post" == post)               // pointer equality
            .order([.ascending("createdAt")])
            .find { [weak self] result in
                switch result {
                case .success(let items):
                    self?.comments = items
                case .failure(let err):
                    self?.showAlert(description: err.localizedDescription)
                }
            }
    }

    @IBAction func onSendTapped(_ sender: UIButton) {
        view.endEditing(true)
        guard let current = User.current else { return }
        let text = (commentTextField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        var c = Comment()
        c.text = text
        c.user = current
        c.post = post

        // optimistic UI (optional): append a local row immediately
        // comments.append(c)

        c.save { [weak self] result in
            switch result {
            case .success:
                self?.commentTextField.text = nil
                self?.updateSendEnabled()
                self?.fetchComments()
            case .failure(let err):
                self?.showAlert(description: err.localizedDescription)
            }
        }
    }
}

extension PostDetailViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        comments.count
    }

    func tableView(_ tableView: UITableView,
                   cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "CommentCell", for: indexPath)
        let c = comments[indexPath.row]

        var cfg = cell.defaultContentConfiguration()
        cfg.text = c.text ?? ""
        // “date · @username”
        let when = DateFormatter.postFormatter.string(from: c.createdAt ?? Date())
        if let name = c.user?.username {
            cfg.secondaryText = "\(when) · @\(name)"
        } else {
            cfg.secondaryText = when
        }
        cell.contentConfiguration = cfg
        return cell
    }
}
