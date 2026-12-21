//
//  LoadableView.m
//  anixart-ios
//
//  Created by Toilettrauma on 11.11.2024.
//

#import <Foundation/Foundation.h>
#import "LoadableView.h"
#import "AppColor.h"

@interface LoadableView ()
@property(nonatomic, retain) UIActivityIndicatorView* act_ind_view;

@property(nonatomic, retain) UILabel* error_label;
@property(nonatomic, retain) UIButton* error_button;
@end

@interface LoadableImageView ()
@property(nonatomic, retain) NSURLSessionTask* url_load_task;
@property(nonatomic) NSUInteger imageGeneration;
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
    
    self.image = nil;

}

static NSUInteger loaded, hits, failures, retries, staticHits;
static NSString *lastFailure;
static NSCache<NSURL*, UIImage*> *imageCache;
static NSURLSession *imageSession;

+(void)initialize {
    if (self != LoadableImageView.class) return;
    imageCache = [NSCache new];
    imageCache.totalCostLimit = 48 * 1024 * 1024;
    NSURLSessionConfiguration *config = NSURLSessionConfiguration.defaultSessionConfiguration;
    config.URLCache = [[NSURLCache alloc] initWithMemoryCapacity:8388608 diskCapacity:134217728 diskPath:@"AnixartPosters"];
    config.HTTPShouldSetCookies = NO;
    config.timeoutIntervalForRequest = 10;
    config.timeoutIntervalForResource = 20;
    config.HTTPMaximumConnectionsPerHost = 5;
    config.waitsForConnectivity = YES;
    imageSession = [NSURLSession sessionWithConfiguration:config];
}
+(NSString*)diagnostics {
    return [NSString stringWithFormat:@"Загружено  %lu\nИз static.anixart.tv  %lu\nИз памяти  %lu\nПовторы  %lu\nОшибки  %lu\n\nПоследняя ошибка\n%@",
        (unsigned long)loaded, (unsigned long)staticHits, (unsigned long)hits, (unsigned long)retries, (unsigned long)failures, lastFailure ?: @"—"];
}
+(void)clearImageCache {
    [imageCache removeAllObjects];
    [imageSession.configuration.URLCache removeAllCachedResponses];
    loaded = hits = failures = retries = staticHits = 0;
    lastFailure = nil;
}
-(void)tryLoadImageWithURL:(NSURL*)url {
    NSUInteger generation = ++_imageGeneration;
    [_url_load_task cancel];
    _url_load_task = nil;
    self.image = nil;
    if (!url.host.length) {
        [_loadable_view endLoading];
        return;
    }
    // Only public poster paths can be shared with the Android static host.
    NSURL *primary = url;
    NSInteger mode = [NSUserDefaults.standardUserDefaults integerForKey:@"images.posterMode"];
    if (mode != 1 && [url.host.lowercaseString isEqualToString:@"s.anixmirai.com"] &&
        [url.scheme.lowercaseString isEqualToString:@"https"] && !url.query && !url.fragment &&
        !url.user && !url.password && !url.port && [url.path hasPrefix:@"/posters/"] &&
        url.pathComponents.count == 3) {
        NSURLComponents *parts = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
        parts.host = @"static.anixart.tv";
        primary = parts.URL ?: url;
    }
    NSURL *key = mode == 2 ? primary : url;
    UIImage *cached = [imageCache objectForKey:key];
    if (cached) {
        ++hits;
        self.image = cached;
        [_loadable_view endLoading];
        return;
    }
    [_loadable_view startLoading];
    [self fetchImage:primary original:key generation:generation retry:NO];
}
-(void)fetchImage:(NSURL*)url original:(NSURL*)original generation:(NSUInteger)generation retry:(BOOL)retry {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    [request setValue:@"image/webp,image/jpeg,image/png,image/*;q=0.8" forHTTPHeaderField:@"Accept"];
    request.cachePolicy = retry ? NSURLRequestReloadIgnoringLocalCacheData : NSURLRequestUseProtocolCachePolicy;
    __weak LoadableImageView *weakSelf = self;
    _url_load_task = [imageSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse*)response statusCode] : 0;
        BOOL ok = !error && status >= 200 && status < 300;
        UIImage *image = ok && data.length ? [UIImage imageWithData:data] : nil;
        if (!image && error) {
            NSCachedURLResponse *saved = [imageSession.configuration.URLCache cachedResponseForRequest:request];
            if (saved.data.length) image = [UIImage imageWithData:saved.data];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            LoadableImageView *view = weakSelf;
            if (!view || generation != view.imageGeneration) return;
            view.url_load_task = nil;
            if (image) {
                ++loaded;
                if ([url.host isEqualToString:@"static.anixart.tv"]) ++staticHits;
                [imageCache setObject:image forKey:original cost:(NSUInteger)(image.size.width * image.size.height * image.scale * image.scale * 4)];
                view.image = image;
            } else if (!retry && (![url isEqual:original] || error || status >= 500 || status == 408 || ok)) {
                ++retries;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                    LoadableImageView *current = weakSelf;
                    if (current && generation == current.imageGeneration)
                        [current fetchImage:original original:original generation:generation retry:YES];
                });
                return;
            } else {
                ++failures;
                NSString *reason = error ? [NSString stringWithFormat:@"%@ %ld", error.domain, (long)error.code] :
                    [NSString stringWithFormat:@"HTTP %ld · %@", (long)status, response.MIMEType ?: @"—"];
                lastFailure = [NSString stringWithFormat:@"%@\n%@", url.host, reason];
            }
            [view.loadable_view endLoading];
        });
    }];
    [_url_load_task resume];
}
-(void)dealloc {
    [_url_load_task cancel];
}
@end
