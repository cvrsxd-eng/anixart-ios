//
//  LoadableView.h
//  anixart-ios
//
//  Created by Toilettrauma on 11.11.2024.
//

#import <UIKit/UIKit.h>

@class LoadableView;

@protocol LoadableViewDelegate <NSObject>

-(void)didReloadForLoadableView:(LoadableView*)loadableView;

@end

@interface LoadableView : UIView
@property(nonatomic, weak) id<LoadableViewDelegate> delegate;

-(void)startLoading;
-(void)endLoading;
-(void)endLoadingWithErrored:(BOOL)errored;
-(void)setErrored:(BOOL)errored;

@end

@interface LoadableImageView : UIImageView
+(NSString*)diagnostics;
+(void)clearImageCache;
+(void)retryFailedImages;

-(void)tryLoadImageWithURL:(NSURL*)url;
@end

// Shares one image request between the foreground and the blurred backdrop.
@interface AXArtworkHeader : UIView
@property(nonatomic, readonly) LoadableImageView *artwork;
@property(nonatomic, getter=isOnline) BOOL online;
-(instancetype)initForProfile:(BOOL)profile;
@end
