//
//  LoadableView.m
//  anixart-ios
//
//  Created by Toilettrauma on 11.11.2024.
//

#import <Foundation/Foundation.h>
#import "LoadableView.h"
#include "PosterRules.hpp"
#import <ImageIO/ImageIO.h>
#import "AppColor.h"

@interface LoadableView ()
@property(nonatomic, retain) UIActivityIndicatorView* act_ind_view;

@property(nonatomic, retain) UILabel* error_label;
@property(nonatomic, retain) UIButton* error_button;
@end

@interface AXImageRequest : NSObject
@property(nonatomic,strong) NSURLSessionTask *task;
@property(nonatomic,strong) NSHashTable<LoadableImageView*> *views;
@property(nonatomic,copy) NSArray<NSURL*> *urls;
@property(nonatomic,copy) NSURL *key;
@end
@implementation AXImageRequest
@end

@interface LoadableImageView ()
@property(nonatomic,strong) AXImageRequest *request;
@property(nonatomic,strong) NSURL *requestedURL;
@property(nonatomic,strong) UIButton *retryImageButton;
-(void)retryImage;
+(void)fetch:(AXImageRequest*)job attempt:(NSUInteger)attempt;
@property(nonatomic, retain) LoadableView* loadable_view;
@end

@implementation LoadableView

-(instancetype)init {
    self = [super init];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    _act_ind_view = [UIActivityIndicatorView new];
    
    _error_label = [UILabel new];
    _error_label.text = NSLocalizedString(@"app.loadable.error.text", "");
    
    _error_button = [UIButton new];
    [_error_button setTitle:NSLocalizedString(@"app.loadable.reload.title", "") forState:UIControlStateNormal];
    [_error_button addTarget:self action:@selector(onRetryPressed:) forControlEvents:UIControlEventTouchUpInside];
    _error_button.layer.cornerRadius = 8;
    _error_button.contentEdgeInsets = UIEdgeInsetsMake(8, 8, 8, 8);
    
    [self addSubview:_act_ind_view];
    
    _act_ind_view.translatesAutoresizingMaskIntoConstraints = NO;
    _error_label.translatesAutoresizingMaskIntoConstraints = NO;
    _error_button.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_act_ind_view.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [_act_ind_view.centerYAnchor constraintEqualToAnchor:self.centerYAnchor]
    ]];
}

-(void)setupLayout {
    _error_label.textColor = [AppColorProvider textColor];
    _error_button.backgroundColor = [AppColorProvider controlSurface];
    [_error_button setTitleColor:[AppColorProvider textColor] forState:UIControlStateNormal];
}

-(void)setErrorHidden:(BOOL)hidden {
    if (hidden) {
        [_error_label removeFromSuperview];
        [_error_button removeFromSuperview];
    } else {
        [self addSubview:_error_label];
        [self addSubview:_error_button];
        
        [NSLayoutConstraint activateConstraints:@[
            [_error_label.topAnchor constraintGreaterThanOrEqualToAnchor:self.layoutMarginsGuide.topAnchor],
            [_error_label.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
            [_error_label.trailingAnchor constraintLessThanOrEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
            [_error_label.centerYAnchor constraintEqualToAnchor:self.layoutMarginsGuide.centerYAnchor],
            [_error_label.centerXAnchor constraintEqualToAnchor:self.layoutMarginsGuide.centerXAnchor],
            
            [_error_button.topAnchor constraintEqualToAnchor:_error_label.bottomAnchor constant:10],
            [_error_button.centerXAnchor constraintEqualToAnchor:self.layoutMarginsGuide.centerXAnchor],
            [_error_button.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
            [_error_button.trailingAnchor constraintLessThanOrEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
            [_error_button.bottomAnchor constraintLessThanOrEqualToAnchor:self.layoutMarginsGuide.bottomAnchor],
        ]];
        
        [_error_label sizeToFit];
        [_error_button sizeToFit];
    }
}

-(void)startLoading {
    [self setErrored:NO];
    [_act_ind_view startAnimating];
}
-(void)endLoading {
    [self endLoadingWithErrored:NO];
}

-(void)endLoadingWithErrored:(BOOL)errored {
    [self setErrored:errored];
    [_act_ind_view stopAnimating];
}

-(void)setErrored:(BOOL)errored {
    [self setErrorHidden:!errored];
}

-(IBAction)onRetryPressed:(UIButton*)sender {
    [_delegate didReloadForLoadableView:self];
}

@end

@implementation LoadableImageView

-(instancetype)init {
    self = [super init];
    
    [self setup];
    
    return self;
}

-(void)setup {
    _loadable_view = [LoadableView new];
    [self addSubview:_loadable_view];
    _loadable_view.translatesAutoresizingMaskIntoConstraints = NO;
    [_loadable_view.topAnchor constraintEqualToAnchor:self.topAnchor].active = YES;
    [_loadable_view.bottomAnchor constraintEqualToAnchor:self.bottomAnchor].active = YES;
    [_loadable_view.leadingAnchor constraintEqualToAnchor:self.leadingAnchor].active = YES;
    [_loadable_view.trailingAnchor constraintEqualToAnchor:self.trailingAnchor].active = YES;
    
    _retryImageButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _retryImageButton.accessibilityLabel = @"Повторить загрузку изображения";
    [_retryImageButton setImage:[UIImage systemImageNamed:@"arrow.clockwise.circle.fill"] forState:UIControlStateNormal];
    _retryImageButton.tintColor = [AppColorProvider textSecondaryColor];
    _retryImageButton.hidden = YES;
    _retryImageButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_retryImageButton addTarget:self action:@selector(retryImage) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_retryImageButton];
    [NSLayoutConstraint activateConstraints:@[
        [_retryImageButton.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [_retryImageButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_retryImageButton.widthAnchor constraintEqualToConstant:44],
        [_retryImageButton.heightAnchor constraintEqualToConstant:44]
    ]];
    self.userInteractionEnabled = YES;
    self.image = nil;

}

// Decode outside the main queue and cap large backdrops before they occupy the image cache.
static UIImage *AXDecodedImage(NSData *data) {
    if (!data.length) return nil;
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);
    if (!source) return nil;
    NSDictionary *options = @{(__bridge NSString*)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
                              (__bridge NSString*)kCGImageSourceCreateThumbnailWithTransform:@YES,
                              (__bridge NSString*)kCGImageSourceShouldCacheImmediately:@YES,
                              (__bridge NSString*)kCGImageSourceThumbnailMaxPixelSize:@1920};
    CGImageRef frame = CGImageSourceCreateThumbnailAtIndex(source,0,(__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (!frame) return [UIImage imageWithData:data];
    UIImage *image = [UIImage imageWithCGImage:frame];
    CGImageRelease(frame);
    return image;
}
static NSUInteger loaded, hits, failures, retries, staticHits, joined, alternateHits;
static NSString *lastFailure;
static NSCache<NSURL*, UIImage*> *imageCache;
static NSURLSession *imageSession;
static NSMutableDictionary<NSURL*,AXImageRequest*> *pendingImages;
static NSHashTable<LoadableImageView*> *failedImages;
static NSString *preferredHost;
static NSTimeInterval preferredUntil;

+(void)initialize {
    if (self != LoadableImageView.class) return;
    imageCache = [NSCache new];
    imageCache.totalCostLimit = 48 * 1024 * 1024;
    imageCache.countLimit = 200;
    pendingImages = [NSMutableDictionary dictionary];
    failedImages = [NSHashTable weakObjectsHashTable];
    NSURLSessionConfiguration *config = NSURLSessionConfiguration.defaultSessionConfiguration;
    config.URLCache = [[NSURLCache alloc] initWithMemoryCapacity:8388608 diskCapacity:134217728 diskPath:@"AnixartPosters"];
    config.HTTPShouldSetCookies = NO;
    config.timeoutIntervalForRequest = 9;
    config.timeoutIntervalForResource = 18;
    config.HTTPMaximumConnectionsPerHost = 5;
    config.waitsForConnectivity = NO;
    imageSession = [NSURLSession sessionWithConfiguration:config];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(retryVisible:) name:UIApplicationWillEnterForegroundNotification object:nil];
}
+(NSString*)diagnostics {
    return [NSString stringWithFormat:@"Загружено  %lu\nИз static.anixart.tv  %lu\nИз памяти  %lu\nОбъединено запросов  %lu\nПовторы  %lu\nС резервного адреса  %lu\nОшибки  %lu\n\nПоследняя ошибка\n%@",
        (unsigned long)loaded,(unsigned long)staticHits,(unsigned long)hits,(unsigned long)joined,
        (unsigned long)retries,(unsigned long)alternateHits,(unsigned long)failures,lastFailure ?: @"—"];
}
+(void)retryVisible:(NSNotification*)note {
    preferredUntil = 0;
    for (LoadableImageView *view in failedImages.allObjects) if (view.window) [view retryImage];
}
+(void)retryFailedImages {
    preferredUntil = 0;
    for (LoadableImageView *view in failedImages.allObjects) [view retryImage];
}
+(void)clearImageCache {
    [imageCache removeAllObjects];
    [imageSession.configuration.URLCache removeAllCachedResponses];
    loaded = hits = failures = retries = staticHits = joined = alternateHits = 0;
    preferredUntil = 0;
    lastFailure = nil;
}
-(UIView*)hitTest:(CGPoint)point withEvent:(UIEvent*)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return hit == _retryImageButton ? hit : nil;
}
-(void)retryImage {
    if (_requestedURL) [self tryLoadImageWithURL:_requestedURL];
}
-(void)tryLoadImageWithURL:(NSURL*)url {
    if (!url.scheme.length && [url.absoluteString hasPrefix:@"//"])
        url = [NSURL URLWithString:[@"https:" stringByAppendingString:url.absoluteString]];
    if ([_requestedURL isEqual:url] && _request && pendingImages[_request.key] == _request) return;
    [failedImages removeObject:self];
    [self detachRequest];
    _requestedURL = url;
    _retryImageButton.hidden = YES;
    self.image = nil;
    if (!url.host.length) {
        [_loadable_view endLoading];
        return;
    }
    // Never forward signed URLs, credentials or arbitrary paths to another host.
    NSString *origin = @"s.anixmirai.com", *mirror = @"static.anixart.tv";
    NSInteger mode = [NSUserDefaults.standardUserDefaults integerForKey:@"images.posterMode"];
    NSURL *key = url;
    NSArray<NSURL*> *candidates = @[url];
    NSURLComponents *parts = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    NSString *path = parts.percentEncodedPath;
    if (([url.host.lowercaseString isEqual:origin] || [url.host.lowercaseString isEqual:mirror]) &&
        ( [url.scheme.lowercaseString isEqual:@"https"] || [url.scheme.lowercaseString isEqual:@"http"] ) &&
        !parts.query && !parts.fragment && !parts.user && !parts.password && !parts.port &&
        posters::publicPath(path.UTF8String)) {
        parts.scheme = @"https";
        parts.host = origin;
        NSURL *a = parts.URL;
        parts.host = mirror;
        NSURL *b = parts.URL;
        if (a && b) {
            BOOL preferOrigin = preferredUntil > CACurrentMediaTime() && [preferredHost isEqual:origin];
            candidates = mode == 1 ? @[a] : mode == 2 ? @[b] : preferOrigin ? @[a,b] : @[b,a];
            key = mode == 2 ? b : a;
        }
    }
    UIImage *cached = [imageCache objectForKey:key];
    if (cached) {
        ++hits;
        self.image = cached;
        [_loadable_view endLoading];
        return;
    }
    [_loadable_view startLoading];
    _request = pendingImages[key];
    BOOL start = !_request;
    if (start) {
        _request = [AXImageRequest new];
        _request.key = key;
        _request.urls = candidates;
        _request.views = [NSHashTable weakObjectsHashTable];
        pendingImages[key] = _request;
    } else ++joined;
    [_request.views addObject:self];
    if (start) [LoadableImageView fetch:_request attempt:0];
}
-(void)detachRequest {
    if (!_request) return;
    [_request.views removeObject:self];
    if (!_request.views.allObjects.count && pendingImages[_request.key] == _request) {
        [_request.task cancel];
        [pendingImages removeObjectForKey:_request.key];
    }
    _request = nil;
}
+(void)fetch:(AXImageRequest*)job attempt:(NSUInteger)attempt {
    if (pendingImages[job.key] != job) return;
    NSURL *url = job.urls[MIN(attempt,job.urls.count-1)];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    [request setValue:@"image/webp,image/jpeg,image/png,image/*;q=0.8" forHTTPHeaderField:@"Accept"];
    BOOL hasAlternate = attempt+1 < job.urls.count;
    if (hasAlternate) request.timeoutInterval = 4;
    if (attempt >= job.urls.count) request.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    job.task = [imageSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse*)response statusCode] : 0;
        BOOL ok = !error && status >= 200 && status < 300;
        UIImage *image = ok ? AXDecodedImage(data) : nil;
        BOOL transient = error || status >= 500 || status == 408 || status == 429;
        if (!image && transient) {
            NSCachedURLResponse *saved = [imageSession.configuration.URLCache cachedResponseForRequest:request];
            if (saved.data.length) image = AXDecodedImage(saved.data);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            job.task = nil;
            if (pendingImages[job.key] != job) return;
            if (!image && posters::shouldRetry(hasAlternate,(unsigned)attempt,error != nil,(int)status)) {
                ++retries;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,hasAlternate ? 0 : NSEC_PER_SEC),dispatch_get_main_queue(), ^{
                    [self fetch:job attempt:attempt+1];
                });
                return;
            }
            [pendingImages removeObjectForKey:job.key];
            if (image) {
                ++loaded;
                if ([url.host isEqual:@"static.anixart.tv"]) ++staticHits;
                if (attempt && job.urls.count > 1) {
                    ++alternateHits;
                    preferredHost = url.host;
                    preferredUntil = CACurrentMediaTime()+180;
                }
                [imageCache setObject:image forKey:job.key cost:(NSUInteger)(image.size.width*image.size.height*image.scale*image.scale*4)];
            } else {
                ++failures;
                NSString *reason = error ? [NSString stringWithFormat:@"%@ %ld",error.domain,(long)error.code] :
                    [NSString stringWithFormat:@"HTTP %ld · %@",(long)status,response.MIMEType ?: @"—"];
                lastFailure = [NSString stringWithFormat:@"%@\n%@",url.host,reason];
            }
            for (LoadableImageView *view in job.views.allObjects) {
                if (view.request != job) continue;
                view.request = nil;
                [view.loadable_view endLoading];
                if (image) view.image = image;
                else {
                    [failedImages addObject:view];
                    view.retryImageButton.hidden = NO;
                }
            }
        });
    }];
    [job.task resume];
}
-(void)dealloc {
    [self detachRequest];
}
@end

@interface AXMirroredImage : LoadableImageView
@property(nonatomic, weak) UIImageView *backdrop;
@end
@implementation AXMirroredImage
-(void)setImage:(UIImage*)image {
    [super setImage:image];
    self.backdrop.image = image;
}
@end

@implementation AXArtworkHeader {
    BOOL _profileMode;
    UIImageView *_back;
    UIVisualEffectView *_blur;
    UIView *_sheet, *_ring, *_presence;
    CAGradientLayer *_fade;
}
-(instancetype)initForProfile:(BOOL)profile {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _profileMode = profile;
    self.clipsToBounds = YES;
    _back = [UIImageView new];
    _back.contentMode = UIViewContentModeScaleAspectFill;
    _back.clipsToBounds = YES;
    _back.backgroundColor = [AppColorProvider foregroundColor1];
    [self addSubview:_back];
    _blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
    [_back addSubview:_blur];
    _fade = [CAGradientLayer layer];
    [self.layer addSublayer:_fade];
    _sheet = [UIView new];
    _sheet.layer.cornerRadius = 28;
    _sheet.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    _sheet.hidden = !profile;
    [self addSubview:_sheet];
    _ring = [UIView new];
    _ring.layer.cornerRadius = profile ? 54 : 30;
    [self addSubview:_ring];
    AXMirroredImage *image = [AXMirroredImage new];
    image.backdrop = _back;
    image.layer.cornerRadius = profile ? 48 : 30;
    image.clipsToBounds = YES;
    image.contentMode = UIViewContentModeScaleAspectFill;
    _artwork = image;
    [self addSubview:image];
    _presence = [UIView new];
    _presence.backgroundColor = UIColor.systemGreenColor;
    _presence.layer.borderWidth = 3;
    _presence.layer.cornerRadius = 10;
    _presence.hidden = YES;
    [self addSubview:_presence];
    return self;
}
-(void)setOnline:(BOOL)value {
    _online = value;
    _presence.hidden = !_profileMode || !value;
}
-(void)traitCollectionDidChange:(UITraitCollection*)previous {
    [super traitCollectionDidChange:previous];
    [self setNeedsLayout];
}
-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.bounds), center = floor(width/2);
    UIColor *surface = [AppColorProvider backgroundColor];
    _sheet.backgroundColor = _ring.backgroundColor = surface;
    _presence.layer.borderColor = surface.CGColor;
    _back.frame = CGRectMake(0,0,width,_profileMode ? 186 : 340);
    _blur.frame = _back.bounds;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _fade.frame = _back.frame;
    _fade.colors = @[(id)[surface colorWithAlphaComponent:.12].CGColor,(id)[surface colorWithAlphaComponent:_profileMode ? .58 : 1].CGColor];
    [CATransaction commit];
    if (_profileMode) {
        _sheet.frame = CGRectMake(0,158,width,80);
        _ring.frame = CGRectMake(center-54,104,108,108);
        _artwork.frame = CGRectInset(_ring.frame,6,6);
        _presence.frame = CGRectMake(center+26,184,20,20);
    } else {
        _ring.frame = CGRectMake(center-100,20,200,300);
        _artwork.frame = _ring.frame;
    }
}
@end
