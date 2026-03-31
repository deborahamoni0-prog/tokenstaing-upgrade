// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

library LibStakingStorage {
    bytes32 internal constant STAKING_STORAGE_POSITION = keccak256("staking.diamond.storage.v1");

    struct PoolInfo {
        address poolAddress;
        address stakingToken;
        address rewardToken;
        uint256 rewardRate;
        uint256 lockPeriod;
        uint256 penaltyRate;
        bool active;
    }

    struct UserInfo {
        uint256 amount;
        uint256 rewardDebt;
        uint256 pendingRewards;
        uint256 stakeTime;
        uint256 lastClaimTime;
    }

    struct Layout {
        address stakingToken;
        address rewardToken;
        uint256 rewardRate;
        uint256 lockPeriod;
        uint256 penaltyRate;
        uint256 lastUpdateTime;
        uint256 rewardPerTokenStored;
        uint256 totalStaked;
        bool initialized;
        mapping(address => UserInfo) userInfo;
        mapping(uint256 => PoolInfo) pools;
        mapping(address => uint256[]) userPools;
        uint256 poolCount;
    }

    function layout() internal pure returns (Layout storage s) {
        bytes32 position = STAKING_STORAGE_POSITION;
        assembly {
            s.slot := position
        }
    }
}
