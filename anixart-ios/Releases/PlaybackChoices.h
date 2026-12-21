#pragma once
#import <UIKit/UIKit.h>
#import "LibanixartApi.h"

@interface AXChoiceCell : UITableViewCell
+(instancetype)cellForTable:(UITableView*)table;
-(void)configure:(NSDictionary*)entry active:(BOOL)active;
@property(nonatomic,strong) UIButton *action;
@end

@interface AXChoiceList : UITableViewController
@property(nonatomic,copy) NSString *context;
@property(nonatomic,copy) NSString *heading;
@property(nonatomic,copy) NSArray<NSDictionary*> *items;
@property(nonatomic,copy) NSNumber *selectedID;
@property(nonatomic,copy) void (^pick)(NSDictionary*);
@property(nonatomic) BOOL voices;
@property(nonatomic) BOOL inPlayer;
@end

NSDictionary *AXVoiceEntry(const anixart::EpisodeType::Ptr& type);
NSDictionary *AXSourceEntry(const anixart::EpisodeSource::Ptr& source);
UIView *AXPlaybackTitle(NSString *title, NSString *context);
