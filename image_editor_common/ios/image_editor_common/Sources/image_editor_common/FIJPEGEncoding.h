// SPDX-License-Identifier: Apache-2.0
// Internal JPEG encoder shared by the iOS editor and merger.
#import <UIKit/UIKit.h>
#import <ImageIO/ImageIO.h>
#import <MobileCoreServices/MobileCoreServices.h>

static inline NSData *FIEncodeJPEGWithColorManagement(CGImageRef image, CGFloat quality) {
    if (!image) return nil;
    // This ImageIO option was introduced in iOS 9.3; keep the prior UIKit
    // encoder for the package's iOS 9.0–9.2 deployment range.
    if (@available(iOS 9.3, *)) {
        CGColorSpaceRef sourceSpace = CGImageGetColorSpace(image);
        CFStringRef sourceName = NULL;
        if (@available(iOS 10.0, *)) {
            sourceName = sourceSpace ? CGColorSpaceCopyName(sourceSpace) : NULL;
        }
        // A device RGB canvas already has encoded device RGB values. Applying Apple's
        // sharing optimization introduces a gray-white shift; the ordinary encoder
        // preserves those values without attaching a generic RGB profile.
        BOOL deviceRGB = sourceName && CFEqual(sourceName, CFSTR("kCGColorSpaceDeviceRGB"));
        BOOL genericRGB = sourceName && CFEqual(sourceName, kCGColorSpaceGenericRGB);
        if (sourceName) CFRelease(sourceName);
        CGImageRef normalized = NULL;
        if (genericRGB) {
            // Preserve the appearance of a calibrated generic RGB source while
            // avoiding the historical generic ICC incompatibility. Draw into an
            // explicit sRGB color space; do not just replace the source ICC label.
            CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
            CGContextRef context = srgb ? CGBitmapContextCreate(NULL, CGImageGetWidth(image),
                CGImageGetHeight(image), 8, 0, srgb, kCGImageAlphaPremultipliedLast) : NULL;
            if (srgb) CGColorSpaceRelease(srgb);
            if (!context) return nil;
            CGContextSetBlendMode(context, kCGBlendModeCopy);
            CGContextDrawImage(context, CGRectMake(0, 0, CGImageGetWidth(image), CGImageGetHeight(image)), image);
            normalized = CGBitmapContextCreateImage(context);
            CGContextRelease(context);
            if (!normalized) return nil;
        }
        NSMutableData *data = [NSMutableData new];
        CGImageDestinationRef destination = CGImageDestinationCreateWithData(
            (__bridge CFMutableDataRef)data, kUTTypeJPEG, 1, NULL);
        if (!destination) {
            if (normalized) CGImageRelease(normalized);
            return nil;
        }
        NSDictionary *options = @{
            (__bridge NSString *)kCGImageDestinationLossyCompressionQuality: @(quality),
            (__bridge NSString *)kCGImageDestinationOptimizeColorForSharing:
                (deviceRGB || genericRGB) ? (__bridge id)kCFBooleanFalse : (__bridge id)kCFBooleanTrue
        };
        CGImageDestinationAddImage(destination, normalized ?: image, (__bridge CFDictionaryRef)options);
        BOOL ok = CGImageDestinationFinalize(destination);
        CFRelease(destination);
        if (normalized) CGImageRelease(normalized);
        return ok ? data : nil;
    } else {
        return UIImageJPEGRepresentation([UIImage imageWithCGImage:image], quality);
    }
}
