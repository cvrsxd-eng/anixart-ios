//
//  ReleaseViewController.h
//  iOSAnixart
//
//  Created by Toilettrauma on 29.08.2024.
//

#import <UIKit/UIKit.h>
#import "LibanixartApi.h"

@interface AXClipList : UITableViewController
@property(nonatomic) int64_t releaseID;
@property(nonatomic) int64_t categoryID;
@property(nonatomic) int64_t profileID;
@end

@interface ReleaseViewController : UIViewController

-(instancetype)initWithRelease:(anixart::Release::Ptr)release;
-(instancetype)initWithReleaseID:(anixart::ReleaseID)release_id;
-(instancetype)initWithRandomRelease;
-(instancetype)initWithRandomCollectionRelease:(anixart::CollectionID)collection_id;

@end
