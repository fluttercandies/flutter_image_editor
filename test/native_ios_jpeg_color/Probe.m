// SPDX-License-Identifier: Apache-2.0
// Native regression test: synthetic RGB fixtures and actual iOS plugin sources.
#import <UIKit/UIKit.h>
#import <ImageIO/ImageIO.h>
#import <MobileCoreServices/MobileCoreServices.h>
#import <objc/runtime.h>
#import "EditorUIImageHandler.h"
#import "FIMerger.h"
#import "FIJPEGEncoding.h"

@interface FIMerger (ProbeMethod)
- (NSData *)outputMemory:(UIImage *)image;
@end
@interface CapturingMerger : FIMerger
@property(nonatomic,strong) UIImage *captured;
@end
@implementation CapturingMerger
- (NSData *)outputMemory:(UIImage *)image { self.captured=image;return [super outputMemory:image]; }
@end

static NSURL *directory;
static NSMutableArray *rows;
static NSString *spaceName(CGImageRef image) {
    CGColorSpaceRef cs=CGImageGetColorSpace(image);
    if (!cs) return @"none";
    CFStringRef name=CGColorSpaceCopyName(cs);
    return name ? CFBridgingRelease(name) : @"unnamed";
}

static UIImage *fixture(CFStringRef colorSpace, BOOL overlay, BOOL alpha) {
    size_t side=overlay ? 64:256;
    CGColorSpaceRef cs=CGColorSpaceCreateWithName(colorSpace);
    if (!cs) return nil;
    CGContextRef c=CGBitmapContextCreate(NULL,side,side,8,side*4,cs,kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    if (!c) return nil;
    CGContextSetRGBFillColor(c,1,1,1,1);
    CGContextFillRect(c,CGRectMake(0,0,side,side));
    if (overlay) {
        CGContextSetRGBFillColor(c,0.05,0.2,0.9,1);
        CGContextFillRect(c,CGRectMake(0,0,side,side));
    } else {
        CGContextSetRGBFillColor(c,0.5,0.5,0.5,1);
        CGContextFillRect(c,CGRectMake(32,48,64,64));
        CGContextSetRGBFillColor(c,0.8,0.2,0.1,1);
        CGContextFillRect(c,CGRectMake(160,48,64,64));
        CGContextSetRGBFillColor(c,0.1,0.9,0.4,1);
        CGContextFillRect(c,CGRectMake(32,160,64,64));
        CGContextSetRGBFillColor(c,0,0,0,1);
        CGContextFillRect(c,CGRectMake(160,160,64,64));
    }
    if (alpha) {
        CGContextClearRect(c,CGRectMake(120,16,48,48));
        CGContextSetBlendMode(c,kCGBlendModeCopy);
        CGContextSetRGBFillColor(c,0.8,0.1,0.7,0.5);
        CGContextFillRect(c,CGRectMake(120,192,48,48));
    }
    CGImageRef image=CGBitmapContextCreateImage(c);
    UIImage *result=image ? [UIImage imageWithCGImage:image] : nil;
    if (image) CGImageRelease(image);
    CGContextRelease(c);
    return result;
}

static NSData *imageIO(CGImageRef cg,int quality,BOOL optimize) {
    NSMutableData *data=[NSMutableData new];
    CGImageDestinationRef dest=CGImageDestinationCreateWithData((__bridge CFMutableDataRef)data,kUTTypeJPEG,1,NULL);
    if (!dest) return nil;
    NSDictionary *opts=@{(id)kCGImageDestinationLossyCompressionQuality:@(quality/100.0),
       (id)kCGImageDestinationOptimizeColorForSharing: optimize ? (__bridge id)kCFBooleanTrue : (__bridge id)kCFBooleanFalse};
    CGImageDestinationAddImage(dest,cg,(__bridge CFDictionaryRef)opts);
    BOOL ok=CGImageDestinationFinalize(dest);
    CFRelease(dest);
    return ok ? data : nil;
}
static NSArray *pointRGB(CGImageRef image,size_t x,size_t y) {
    CGImageRef cropped=CGImageCreateWithImageInRect(image,CGRectMake(x,y,1,1));
    if (!cropped) return @[];
    uint8_t pixel[4]={0};
    CGColorSpaceRef srgb=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c=CGBitmapContextCreate(pixel,1,1,8,4,srgb,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(srgb);
    if (!c) { CGImageRelease(cropped);return @[];}
    CGContextDrawImage(c,CGRectMake(0,0,1,1),cropped);
    CGContextRelease(c);CGImageRelease(cropped);
    return @[@(pixel[0]),@(pixel[1]),@(pixel[2]),@(pixel[3])];
}
static void save(NSString *stem,NSString *encoder,NSData *data,int quality,NSString *srcName) {
    if (!data || !data.length) exit(20);
    NSString *ext=[encoder isEqualToString:@"png"] ? @"png":@"jpg";
    NSString *filename=[NSString stringWithFormat:@"%@-%@-%d.%@",stem,encoder,quality,ext];
    NSURL *url=[directory URLByAppendingPathComponent:filename];
    if (![data writeToURL:url atomically:YES]) exit(21);
    CGImageSourceRef src=CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);
    if (!src) exit(22);
    CGImageRef cg=CGImageSourceCreateImageAtIndex(src,0,NULL);
    if (!cg || CGImageGetWidth(cg)!=256 || CGImageGetHeight(cg)!=256) exit(23);
    NSDictionary *props=CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src,0,NULL));
    [rows addObject:@{@"case":stem,@"encoder":encoder,@"quality":@(quality),@"file":filename,@"bytes":@(data.length),
                      @"input_space":srcName,@"decoded_space":spaceName(cg),
                      @"profile_name":props[(__bridge NSString *)kCGImagePropertyProfileName] ?: @"",
                      @"srgb_samples":@{@"white_tl":pointRGB(cg,16,16),@"white_br":pointRGB(cg,240,240),
                                         @"gray":pointRGB(cg,64,176),@"red":pointRGB(cg,192,176),
                                         @"green":pointRGB(cg,64,64),@"black":pointRGB(cg,192,64),
                                         @"center":pointRGB(cg,128,128),@"alpha_clear":pointRGB(cg,144,216),@"alpha_half":pointRGB(cg,144,40)}}];
    CGImageRelease(cg);CFRelease(src);
}
static void benchmark(void) {
    directory=[[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
    rows=[NSMutableArray array];
    NSArray *spaces=@[@"srgb",@"generic",@"displayp3"];
    NSArray *profiles=@[(__bridge NSString *)kCGColorSpaceSRGB,(__bridge NSString *)kCGColorSpaceGenericRGB,(__bridge NSString *)kCGColorSpaceDisplayP3];
    UIImage *overlay=fixture(kCGColorSpaceSRGB,YES,NO);
    if (!overlay) exit(24);
    NSData *overlayPNG=UIImagePNGRepresentation(overlay);
    Ivar outIvar=class_getInstanceVariable([EditorUIImageHandler class],"outImage");
    if (!outIvar) exit(25);
    for (NSUInteger i=0;i<spaces.count;i++) {
        @autoreleasepool {
            for (int alpha=0;alpha<=1;alpha++) {
            UIImage *input=fixture((__bridge CFStringRef)profiles[i],NO,alpha);
            if (!input) { NSLog(@"unsupported source space %@",spaces[i]); continue;}
            for (int mix=0;mix<=1;mix++) {
                @autoreleasepool {
                    EditorUIImageHandler *handler=[EditorUIImageHandler new];
                    handler.image=input;
                    FIEditorOptionGroup *group=[FIEditorOptionGroup new];
                    FIFormatOption *format=[FIFormatOption new];
                    group.fmt=format; handler.optionGroup=group;
                    FIMixImageOption *op=[FIMixImageOption new];
                    op.src=overlayPNG;op.x=96;op.y=96;op.width=64;op.height=64;op.blendMode=@(kCGBlendModeNormal);
                    group.options=mix ? @[op] : @[];
                    [handler handleImage];
                    // Read production handler result using documented Objective-C runtime.
                    // This isolates the exact encoder input; the plugin implementation is not modified.
                    UIImage *out=object_getIvar(handler,outIvar);
                    if (![out isKindOfClass:[UIImage class]] || !out.CGImage) exit(26);
                    NSString *stem=[NSString stringWithFormat:@"%@%@-%@",spaces[i],alpha?@"-alpha":@"",mix?@"composed":@"direct"];
                    NSString *inputSpace=spaceName(out.CGImage);
                    format.format=0; format.quality=100;
                    save(stem,@"png",[handler outputMemory],100,inputSpace);
                    format.format=1;
                    for (NSNumber *q in @[@80,@95,@100]) {
                        int quality=q.intValue;format.quality=quality;
                        NSData *pn=[handler outputMemory];
                        NSData *on=imageIO(out.CGImage,quality,YES);
                        NSData *off=imageIO(out.CGImage,quality,NO);
                        NSData *legacy=UIImageJPEGRepresentation(out,quality/100.0);
                        save(stem,@"plugin",pn,quality,inputSpace);
                        save(stem,@"imageio-on",on,quality,inputSpace);
                        save(stem,@"imageio-off",off,quality,inputSpace);
                        save(stem,@"legacy-uikit",legacy,quality,inputSpace);
                        save(stem,@"candidate",FIEncodeJPEGWithColorManagement(out.CGImage,quality/100.0),quality,inputSpace);
                    }
                }
            }
            @autoreleasepool {
                // Exercise the same entry point used in #136: FIMerger.process.
                CapturingMerger *merger=[CapturingMerger new];
                FIMergeOption *opts=[FIMergeOption new];opts.size=CGSizeMake(256,256);
                FIMergeImage *bg=[FIMergeImage new];bg.data=UIImagePNGRepresentation(input);bg.x=0;bg.y=0;bg.width=256;bg.height=256;
                FIMergeImage *fg=[FIMergeImage new];fg.data=overlayPNG;fg.x=96;fg.y=96;fg.width=64;fg.height=64;
                opts.images=@[bg,fg];FIFormatOption *fmt=[FIFormatOption new];opts.format=fmt;merger.option=opts;
                NSString *stem=[NSString stringWithFormat:@"%@%@-merger",spaces[i],alpha?@"-alpha":@""];
                fmt.format=0;fmt.quality=100;
                NSData *png=[merger process];NSString *inputSpace=spaceName(merger.captured.CGImage);
                save(stem,@"png",png,100,inputSpace);
                fmt.format=1;
                for (NSNumber *q in @[@80,@95,@100]) {
                    int quality=q.intValue;fmt.quality=quality;
                    NSData *current=[merger process];
                    UIImage *out=merger.captured;
                    if (!out.CGImage) exit(30);
                    save(stem,@"plugin",current,quality,inputSpace);
                    save(stem,@"imageio-on",imageIO(out.CGImage,quality,YES),quality,inputSpace);
                    save(stem,@"imageio-off",imageIO(out.CGImage,quality,NO),quality,inputSpace);
                    save(stem,@"legacy-uikit",UIImageJPEGRepresentation(out,quality/100.0),quality,inputSpace);
                    save(stem,@"candidate",FIEncodeJPEGWithColorManagement(out.CGImage,quality/100.0),quality,inputSpace);
                }
            }
            } // alpha cases
        }
    }
    if (rows.count < 192) exit(27);
    NSDictionary *report=@{@"schema":@1,@"systemVersion":[UIDevice currentDevice].systemVersion,@"rows":rows};
    NSData *json=[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:nil];
    if (![json writeToURL:[directory URLByAppendingPathComponent:@"report.json"] atomically:YES]) exit(28);
    printf("JPEG_COLOR_PROBE_OK %lu\n",(unsigned long)rows.count);fflush(stdout);
}

@interface ProbeDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation ProbeDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options { return YES; }
@end
@interface ProbeSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation ProbeSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    if (![scene isKindOfClass:[UIWindowScene class]]) exit(29);
    self.window=[[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController=[UIViewController new];[self.window makeKeyAndVisible];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{ @autoreleasepool {benchmark();} exit(0); });
}
@end
int main(int argc,char**argv) { @autoreleasepool {return UIApplicationMain(argc,argv,nil,NSStringFromClass([ProbeDelegate class]));} }
