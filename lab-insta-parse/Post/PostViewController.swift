//
//  PostViewController.swift
//  lab-insta-parse
//
//  Created by Charlie Hieger on 11/1/22.
//

import UIKit
import PhotosUI
import ParseSwift
import CoreLocation

class PostViewController: UIViewController {

    // MARK: Outlets
    @IBOutlet weak var shareButton: UIBarButtonItem!
    @IBOutlet weak var captionTextField: UITextField!
    @IBOutlet weak var previewImageView: UIImageView!

    private var pickedImage: UIImage?

    override func viewDidLoad() {
        super.viewDidLoad()
    }

    @IBAction func onPickedImageTapped(_ sender: UIBarButtonItem) {
        // Create and configure PHPickerViewController
        var config = PHPickerConfiguration()
        config.filter = .images
        config.preferredAssetRepresentationMode = .current
        config.selectionLimit = 1

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    @IBAction func onShareTapped(_ sender: Any) {
        // Dismiss Keyboard
        view.endEditing(true)

        // Unwrap optional pickedImage and create JPEG data
        guard let image = pickedImage,
              let imageData = image.jpegData(compressionQuality: 0.1) else {
            return
        }

        // Create a Parse File
        let imageFile = ParseFile(name: "image.jpg", data: imageData)

        // Create Post object
        var post = Post()
        post.imageFile = imageFile
        post.caption = captionTextField.text
        post.user = User.current

        // Save post (async)
        post.save { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let post):
                    print("✅ Post Saved! \(post)")

                    // ---- Pt 2: Update user's last posted date ----
                    if var currentUser = User.current {
                        currentUser.lastPostedDate = Date()
                        currentUser.save { [weak self] userResult in
                            DispatchQueue.main.async {
                                switch userResult {
                                case .success(let user):
                                    print("✅ User Saved! \(user)")

                                    // Clear compose UI
                                    self?.captionTextField.text = nil
                                    self?.previewImageView.image = nil
                                    self?.pickedImage = nil

                                    // Notify feed to refresh immediately (optional)
                                    NotificationCenter.default.post(name: .didCreatePost, object: nil)

                                    // If using a tab bar, jump to the Feed tab (adjust index if needed)
                                    self?.tabBarController?.selectedIndex = 0

                                    // Close this screen (handles push or modal)
                                    if let nav = self?.navigationController {
                                        nav.popViewController(animated: true)
                                    } else {
                                        self?.dismiss(animated: true)
                                    }

                                case .failure(let error):
                                    self?.showAlert(description: error.localizedDescription)
                                    // Still return to feed even if user save failed (optional):
                                    self?.tabBarController?.selectedIndex = 0
                                    if let nav = self?.navigationController {
                                        nav.popViewController(animated: true)
                                    } else {
                                        self?.dismiss(animated: true)
                                    }
                                }
                            }
                        }
                    } else {
                        // No current user (shouldn't happen), but still return to feed
                        self?.tabBarController?.selectedIndex = 0
                        if let nav = self?.navigationController {
                            nav.popViewController(animated: true)
                        } else {
                            self?.dismiss(animated: true)
                        }
                    }

                case .failure(let error):
                    self?.showAlert(description: error.localizedDescription)
                }
            }
        }
    }

    @IBAction func onTakePhotoTapped(_ sender: Any) {
        // Present camera (device only)
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            print("❌📷 Camera not available")
            return
        }

        let imagePicker = UIImagePickerController()
        imagePicker.sourceType = .camera
        imagePicker.allowsEditing = true
        imagePicker.delegate = self
        present(imagePicker, animated: true)
    }

    @IBAction func onViewTapped(_ sender: Any) {
        // Dismiss keyboard
        view.endEditing(true)
    }
}

// MARK: - PHPickerViewControllerDelegate
extension PostViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)

        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self) else { return }

        provider.loadObject(ofClass: UIImage.self) { [weak self] object, error in
            guard let image = object as? UIImage else {
                self?.showAlert()
                return
            }

            if let error = error {
                self?.showAlert(description: error.localizedDescription)
                return
            } else {
                DispatchQueue.main.async {
                    self?.previewImageView.image = image
                    self?.pickedImage = image
                }
            }
        }
    }
}

// MARK: - UIImagePickerControllerDelegate + UINavigationControllerDelegate
extension PostViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {

        picker.dismiss(animated: true)

        guard let image = info[.editedImage] as? UIImage else {
            print("❌📷 Unable to get image")
            return
        }

        previewImageView.image = image
        pickedImage = image
    }
}

// Optional notification to allow the feed to reload immediately when a post is created.
extension Notification.Name {
    static let didCreatePost = Notification.Name("didCreatePost")
}
