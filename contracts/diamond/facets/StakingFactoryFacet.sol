// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ERC20} from "../../erc20.sol";
import {StakingPool} from "../../staking.sol";
import {LibDiamond} from "../libraries/LibDiamond.sol";
import {LibStakingStorage} from "../libraries/LibStakingStorage.sol";

interface IManagedStakingPool {
    function setRewardRate(uint256 newRate) external;
    function setLockPeriod(uint256 newPeriod) external;
    function setPenaltyRate(uint256 newRate) external;
}

contract StakingFactoryFacet {
    event PoolCreated(
        uint256 indexed poolId,
        address indexed poolAddress,
        address stakingToken,
        address rewardToken,
        uint256 rewardRate,
        uint256 lockPeriod,
        uint256 penaltyRate
    );

    event PoolDeactivated(uint256 indexed poolId);
    event PoolActivated(uint256 indexed poolId);

    function createPool(
        address stakingToken,
        address rewardToken,
        uint256 rewardRate,
        uint256 lockPeriod,
        uint256 penaltyRate
    ) external returns (uint256 poolId, address poolAddress) {
        LibDiamond.enforceIsContractOwner();
        require(stakingToken != address(0), "Invalid staking token");
        require(rewardToken != address(0), "Invalid reward token");

        LibStakingStorage.Layout storage s = LibStakingStorage.layout();

        poolId = s.poolCount;

        StakingPool pool = new StakingPool(stakingToken, rewardToken, rewardRate, lockPeriod, penaltyRate);
        poolAddress = address(pool);

        s.pools[poolId] = LibStakingStorage.PoolInfo({
            poolAddress: poolAddress,
            stakingToken: stakingToken,
            rewardToken: rewardToken,
            rewardRate: rewardRate,
            lockPeriod: lockPeriod,
            penaltyRate: penaltyRate,
            active: true
        });

        s.poolCount++;

        emit PoolCreated(poolId, poolAddress, stakingToken, rewardToken, rewardRate, lockPeriod, penaltyRate);
    }

    function getPool(uint256 poolId) external view returns (LibStakingStorage.PoolInfo memory) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        require(poolId < s.poolCount, "Pool does not exist");
        return s.pools[poolId];
    }

    function getAllPools() external view returns (LibStakingStorage.PoolInfo[] memory) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.PoolInfo[] memory allPools = new LibStakingStorage.PoolInfo[](s.poolCount);

        for (uint256 i; i < s.poolCount; i++) {
            allPools[i] = s.pools[i];
        }

        return allPools;
    }

    function poolCount() external view returns (uint256) {
        return LibStakingStorage.layout().poolCount;
    }

    function deactivatePool(uint256 poolId) external {
        LibDiamond.enforceIsContractOwner();
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        require(poolId < s.poolCount, "Pool does not exist");

        s.pools[poolId].active = false;
        emit PoolDeactivated(poolId);
    }

    function activatePool(uint256 poolId) external {
        LibDiamond.enforceIsContractOwner();
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        require(poolId < s.poolCount, "Pool does not exist");

        s.pools[poolId].active = true;
        emit PoolActivated(poolId);
    }

    function updatePoolParams(
        uint256 poolId,
        uint256 newRewardRate,
        uint256 newLockPeriod,
        uint256 newPenaltyRate
    ) external {
        LibDiamond.enforceIsContractOwner();
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        require(poolId < s.poolCount, "Pool does not exist");

        LibStakingStorage.PoolInfo storage pool = s.pools[poolId];
        IManagedStakingPool managedPool = IManagedStakingPool(pool.poolAddress);

        if (newRewardRate != pool.rewardRate) {
            managedPool.setRewardRate(newRewardRate);
            pool.rewardRate = newRewardRate;
        }

        if (newLockPeriod != pool.lockPeriod) {
            managedPool.setLockPeriod(newLockPeriod);
            pool.lockPeriod = newLockPeriod;
        }

        if (newPenaltyRate != pool.penaltyRate) {
            managedPool.setPenaltyRate(newPenaltyRate);
            pool.penaltyRate = newPenaltyRate;
        }
    }

    function fundPool(uint256 poolId, uint256 amount) external {
        LibDiamond.enforceIsContractOwner();
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        require(poolId < s.poolCount, "Pool does not exist");

        LibStakingStorage.PoolInfo storage pool = s.pools[poolId];
        require(
            ERC20(pool.rewardToken).transferFrom(msg.sender, pool.poolAddress, amount),
            "Transfer failed"
        );
    }
}
