// Native, synthetic iPhoneSimulator measurement only. The actual app plugin
// EditorUIImageHandler and FIConvertUtils sources are compiled alongside this.
#import <UIKit/UIKit.h>
#import <mach/mach.h>
#import "EditorUIImageHandler.h"

@interface EditorUIImageHandler (ProbeVisibleMethod)
- (void)mixImage:(FIMixImageOption *)option;
@end

static NSDictionary *sample(NSString *phase, NSUInteger iteration) {
    task_vm_info_data_t vm = {0};
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    kern_return_t status = task_info(mach_task_self(), TASK_VM_INFO,
                                    (task_info_t)&vm, &count);
    if (status != KERN_SUCCESS) {
        fprintf(stderr, "task_info failed: %d\n", status);
        exit(2);
    }
    return @{@"phase": phase, @"iteration": @(iteration),
             @"phys_footprint": @(vm.phys_footprint),
             @"resident_size": @(vm.resident_size)};
}

@interface MeasuringHandler : EditorUIImageHandler
@property(nonatomic, strong) NSMutableArray<NSDictionary *> *samples;
@property(nonatomic, assign) NSUInteger iteration;
@end

@implementation MeasuringHandler
- (void)mixImage:(FIMixImageOption *)option {
    self.iteration += 1;
    [self.samples addObject:sample(@"before_mix", self.iteration)];
    [super mixImage:option];
    [self.samples addObject:sample(@"after_mix", self.iteration)];
}
@end

static UIImage *baseImage(CGFloat side) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), YES, 1.0);
    [[UIColor whiteColor] setFill];
    UIRectFill(CGRectMake(0, 0, side, side));
    [[UIColor darkGrayColor] setFill];
    UIRectFill(CGRectMake(0, 0, side / 2, side / 2));
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}

static NSData *overlayImage(void) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(256, 256), NO, 1.0);
    [[UIColor colorWithRed:1 green:0 blue:0 alpha:0.5] setFill];
    UIRectFill(CGRectMake(0, 0, 128, 256));
    [[UIColor colorWithRed:0 green:1 blue:0 alpha:0.75] setFill];
    UIRectFill(CGRectMake(128, 0, 128, 256));
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return UIImagePNGRepresentation(out);
}

static void benchmark(NSUInteger layers) {
    const NSUInteger side = 2048;
    // The app holds only this result/report across the same outer pool as
    // FIEPlugin.asyncExec. Each process runs one case to avoid allocator reuse
    // between the baseline and candidate variants.
    NSMutableArray<NSDictionary *> *samples = [NSMutableArray array];
    NSURL *outputURL = nil;
    @autoreleasepool {
        UIImage *input = baseImage(side);
        NSData *overlay = overlayImage();
        if (!input || !overlay) exit(3);
        NSMutableArray *options = [NSMutableArray arrayWithCapacity:layers];
        for (NSUInteger i = 0; i < layers; i++) {
            FIMixImageOption *mix = [FIMixImageOption new];
            mix.x = (int)((i * 157) % (side - 256));
            mix.y = (int)((i * 233) % (side - 256));
            mix.width = 256;
            mix.height = 256;
            mix.src = overlay;
            mix.blendMode = @(kCGBlendModeNormal);
            [options addObject:mix];
        }
        FIFormatOption *format = [FIFormatOption new];
        format.format = 0; // PNG, lossless to compare candidate output exactly.
        format.quality = 100;
        FIEditorOptionGroup *group = [FIEditorOptionGroup new];
        group.options = options;
        group.fmt = format;
        MeasuringHandler *handler = [MeasuringHandler new];
        handler.image = input;
        handler.optionGroup = group;
        handler.samples = samples;
        [samples addObject:sample(@"before_handle", 0)];
        [handler handleImage]; // actual published source, not a stand-in.
        [samples addObject:sample(@"after_handle", layers)];
        if (handler.iteration != layers) exit(4);
        NSData *result = [handler outputMemory];
        [samples addObject:sample(@"after_encode", layers)];
        if (!result) exit(5);
        UIImage *decoded = [UIImage imageWithData:result];
        if (!decoded || CGImageGetWidth(decoded.CGImage) != side ||
            CGImageGetHeight(decoded.CGImage) != side) exit(6);
        NSURL *documents = [[[NSFileManager defaultManager]
            URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
        outputURL = [documents URLByAppendingPathComponent:@"result.png"];
        NSError *error = nil;
        if (![result writeToURL:outputURL options:NSDataWritingAtomic error:&error]) {
            fprintf(stderr, "PNG write failure: %s\n", error.description.UTF8String);
            exit(7);
        }
    }
    [samples addObject:sample(@"after_outer_pool", layers)];
    NSDictionary *report = @{@"schema": @1, @"size": @(side), @"layers": @(layers),
        @"samples": samples, @"png": outputURL.lastPathComponent,
        @"systemVersion": [UIDevice currentDevice].systemVersion};
    NSError *error = nil;
    NSData *json = [NSJSONSerialization dataWithJSONObject:report
        options:NSJSONWritingPrettyPrinted error:&error];
    NSURL *reportURL = [[outputURL URLByDeletingLastPathComponent]
        URLByAppendingPathComponent:@"report.json"];
    if (!json || ![json writeToURL:reportURL options:NSDataWritingAtomic error:&error]) {
        fprintf(stderr, "JSON write failure: %s\n", error.description.UTF8String);
        exit(8);
    }
    puts("MIX_MEMORY_PROBE_OK");
    fflush(stdout);
}

@interface ProbeDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation ProbeDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    (void)application; (void)options;
    return YES;
}
@end

@interface ProbeSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@end
@implementation ProbeSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session
                    options:(UISceneConnectionOptions *)connectionOptions {
    (void)session; (void)connectionOptions;
    if (![scene isKindOfClass:[UIWindowScene class]]) exit(9);
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [UIViewController new];
    [self.window makeKeyAndVisible];
    NSUInteger layers = (NSUInteger)[[[NSProcessInfo processInfo] arguments].lastObject integerValue];
    if (layers != 12 && layers != 24) exit(9);
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        @autoreleasepool {
            benchmark(layers);
        }
        exit(0);
    });
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([ProbeDelegate class]));
    }
}
