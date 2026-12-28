#pragma once
#import <UIKit/UIKit.h>
#import "LibanixartApi.h"

@interface PlayerViewController : UIViewController
-(instancetype)initWithRelease:(anixart::ReleaseID)releaseID
                          type:(anixart::EpisodeTypeID)typeID
                        source:(anixart::EpisodeSourceID)sourceID
                         title:(NSString*)title
                      typeName:(NSString*)typeName
                    sourceName:(NSString*)sourceName
                      episodes:(const std::vector<anixart::Episode::Ptr>&)episodes
                         index:(NSInteger)index;
+(NSDictionary*)lastSession:(anixart::ReleaseID)releaseID;
+(double)progressForRelease:(anixart::ReleaseID)releaseID source:(anixart::EpisodeSourceID)sourceID position:(int32_t)position;
+(NSNumber*)preferredSourceFor:(anixart::ReleaseID)releaseID voice:(anixart::EpisodeTypeID)voice;
+(NSString*)episodeProgress:(anixart::ReleaseID)releaseID source:(anixart::EpisodeSourceID)source position:(int32_t)position watched:(BOOL)watched;
+(NSString*)timeString:(double)seconds;
@end

@interface PlaybackSettingsController : UITableViewController
@end
