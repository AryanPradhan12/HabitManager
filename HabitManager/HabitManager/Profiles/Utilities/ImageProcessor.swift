//
//  ImageProcessor.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 16/12/2026.
//

import Foundation
import UIKit

enum ImageProcessingError: LocalizedError {

    case invalidImage
    case compressionFailed
    case imageTooLarge

    var errorDescription: String? {

        switch self {

        case .invalidImage:
            return "The selected image could not be opened."

        case .compressionFailed:
            return "Unable to compress the selected image."

        case .imageTooLarge:
            return "The processed image exceeds the maximum size."

        }

    }

}

struct ImageProcessor {

    static let maximumDimension: CGFloat = 512

    static let maximumFileSize = 1024 * 1024

    // Convert the selected image into a compressed JPEG.

    static func processImage(
        _ data: Data
    ) throws -> Data {

        guard let image = UIImage(data: data),
              image.size.width > 0,
              image.size.height > 0 else {

            throw ImageProcessingError.invalidImage

        }

        let resizedImage = resizeImage(image)

        var compressionQuality: CGFloat = 0.8

        // Reduce compression quality until the image
        // satisfies the maximum file size.

        while compressionQuality >= 0.1 {

            guard let compressedData = resizedImage.jpegData(
                compressionQuality: compressionQuality
            ) else {

                throw ImageProcessingError.compressionFailed

            }

            if compressedData.count <= maximumFileSize {

                return compressedData

            }

            compressionQuality -= 0.1

        }

        throw ImageProcessingError.imageTooLarge

    }

    // Resize the image while preserving its aspect ratio.

    private static func resizeImage(
        _ image: UIImage
    ) -> UIImage {

        let originalSize = image.size

        let largestDimension = max(
            originalSize.width,
            originalSize.height
        )

        let scale = min(
            maximumDimension / largestDimension,
            1
        )

        let newSize = CGSize(
            width: max(1, originalSize.width * scale),
            height: max(1, originalSize.height * scale)
        )

        let format = UIGraphicsImageRendererFormat()

        // Ensure the output dimensions represent pixels.

        format.scale = 1

        format.opaque = true

        let renderer = UIGraphicsImageRenderer(
            size: newSize,
            format: format
        )

        return renderer.image { context in

            let rectangle = CGRect(
                origin: .zero,
                size: newSize
            )

            UIColor.white.setFill()

            context.fill(rectangle)

            image.draw(in: rectangle)

        }

    }

}
