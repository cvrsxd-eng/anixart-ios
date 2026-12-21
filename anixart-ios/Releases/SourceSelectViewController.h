//
//  SourceSelectViewController.h
//  iOSAnixart
//
//  Created by Toilettrauma on 30.09.2024.
//

#import <UIKit/UIKit.h>
#import "PlaybackChoices.h"

@interface SourceSelectViewController : AXChoiceList

@property(nonatomic, copy) NSString *releaseTitle;
-(instancetype)initWithReleaseID:(anixart::ReleaseID)release_id typeID:(anixart::EpisodeTypeID)type_id typeName:(NSString*)type_name;
@end
