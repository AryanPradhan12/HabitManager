//
//  ProfilemagePicker.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 16/12/2026.
//

import SwiftUI
import PhotosUI
import UIKit

struct ProfileImagePicker: View {

    @Binding var imageData: Data?

    @Binding var removeExistingImage: Bool

    let existingImageURL: String?

    @State private var selectedItem: PhotosPickerItem?

    @Binding var isProcessing: Bool

    @State private var errorMessage = ""

    var body: some View {

        VStack(spacing: 12) {

            profileImage

            
            PhotosPicker(
                selection: Binding(
                    get: {
                        selectedItem
                    },
                    set: { newItem in

                        // Disable saving immediately when a new
                        // photograph is selected.

                        if newItem != selectedItem {

                            isProcessing = newItem != nil
                            selectedItem = newItem

                        }

                    }
                ),
                matching: .images
            ) {
                Text(hasImage
                     ? "Change photo"
                     : "Add profile photo")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.green)

            }
            .disabled(isProcessing)

            if hasImage {

                Button("Remove photo", role: .destructive) {

                    imageData = nil
                    removeExistingImage = true
                    selectedItem = nil
                    errorMessage = ""

                }
                .font(.caption)
                .disabled(isProcessing)

            }

            if !errorMessage.isEmpty {

                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)

            }

        }
        .frame(maxWidth: .infinity)
        .task(id: selectedItem) {

            await processSelectedImage()

        }

    }

    // Determine whether a profile image is available.

    private var hasImage: Bool {

        imageData != nil
            || (
                existingImageURL != nil
                && !removeExistingImage
            )

    }

    // Display the selected or existing profile image.

    private var profileImage: some View {

        Group {

            if isProcessing {

                ProgressView()

            } else if let imageData,
                      let image = UIImage(data: imageData) {

                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()

            } else if !removeExistingImage,
                      let existingImageURL,
                      let url = URL(string: existingImageURL) {

                AsyncImage(url: url) { phase in

                    if let image = phase.image {

                        image
                            .resizable()
                            .scaledToFill()

                    } else {

                        placeholderImage

                    }

                }

            } else {

                placeholderImage

            }

        }
        .frame(width: 110, height: 110)
        .clipShape(Circle())

    }

    // Default image when no photo has been selected.

    private var placeholderImage: some View {

        Image(systemName: "person.crop.circle.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(.green)

    }

    // Load and compress the selected photograph.

    @MainActor
    private func processSelectedImage() async {

        guard let item = selectedItem else {

            isProcessing = false

            return

        }

        isProcessing = true
        errorMessage = ""

        defer {

            // Only reset the processing state if this
            // task still belongs to the selected image.

            if selectedItem == item {

                isProcessing = false

            }

        }

        do {

            // Retrieve the selected photograph.

            guard let data = try await item.loadTransferable(
                type: Data.self
            ) else {

                throw ImageProcessingError.invalidImage

            }

            try Task.checkCancellation()

            // Resize and compress the photograph.

            let processedData = try ImageProcessor.processImage(
                data
            )

            // Prevent cancelled or outdated tasks from
            // replacing the currently selected photograph.

            guard selectedItem == item,
                  !Task.isCancelled else {

                return

            }

            imageData = processedData

            removeExistingImage = false

        } catch is CancellationError {

            // The image processing task was cancelled.

        } catch {

            guard selectedItem == item,
                  !Task.isCancelled else {

                return

            }

            errorMessage = error.localizedDescription

        }

    }


}

