//
//  TypeSelectViewController.h
//  iOSAnixart
//
//  Created by Toilettrauma on 30.09.2024.
//

#import <UIKit/UIKit.h>
#import "PlaybackChoices.h"

@interface TypeSelectViewController : AXChoiceList

@property(nonatomic, copy) NSString *releaseTitle;
-(instancetype)initWithReleaseID:(anixart::ReleaseID)release_id;
@end
