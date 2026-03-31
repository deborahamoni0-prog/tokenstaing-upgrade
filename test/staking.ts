import { expect } from "chai";
import { network } from "hardhat";

const { ethers } = await network.connect();

describe("Staking Diamond", function () {
  const REWARD_RATE = 10n ** 18n;
  const LOCK_PERIOD = 7n * 24n * 60n * 60n;
  const PENALTY_RATE = 1000n;
  const INITIAL_SUPPLY = 1_000_000n * 10n ** 18n;

  async function increaseTime(seconds: bigint) {
    await ethers.provider.send("evm_increaseTime", [Number(seconds)]);
    await ethers.provider.send("evm_mine", []);
  }

  function selectors(contract: any): string[] {
    return contract.interface.fragments
      .filter((f: any) => f.type === "function")
      .map((f: any) => contract.interface.getFunction(f.name).selector);
  }

  async function deployDiamondFixture() {
    const [owner, user1, user2] = await ethers.getSigners();

    const MockERC20 = await ethers.getContractFactory("MockERC20");
    const stakingToken = await MockERC20.deploy("Stake", "STK", 18, INITIAL_SUPPLY);
    const rewardToken = await MockERC20.deploy("Reward", "RWD", 18, INITIAL_SUPPLY);

    const DiamondCutFacet = await ethers.getContractFactory("DiamondCutFacet");
    const diamondCutFacet = await DiamondCutFacet.deploy();

    const Diamond = await ethers.getContractFactory("Diamond");
    const diamond = await Diamond.deploy(owner.address, await diamondCutFacet.getAddress());

    const DiamondLoupeFacet = await ethers.getContractFactory("DiamondLoupeFacet");
    const loupeFacet = await DiamondLoupeFacet.deploy();

    const OwnershipFacet = await ethers.getContractFactory("OwnershipFacet");
    const ownershipFacet = await OwnershipFacet.deploy();

    const StakingFacet = await ethers.getContractFactory("StakingFacet");
    const stakingFacet = await StakingFacet.deploy();

    const StakingAdminFacet = await ethers.getContractFactory("StakingAdminFacet");
    const stakingAdminFacet = await StakingAdminFacet.deploy();

    const StakingViewFacet = await ethers.getContractFactory("StakingViewFacet");
    const stakingViewFacet = await StakingViewFacet.deploy();

    const StakingFactoryFacet = await ethers.getContractFactory("StakingFactoryFacet");
    const stakingFactoryFacet = await StakingFactoryFacet.deploy();

    const StakingInit = await ethers.getContractFactory("StakingInit");
    const stakingInit = await StakingInit.deploy();

    const cut = [
      {
        facetAddress: await loupeFacet.getAddress(),
        action: 0,
        functionSelectors: selectors(loupeFacet),
      },
      {
        facetAddress: await ownershipFacet.getAddress(),
        action: 0,
        functionSelectors: selectors(ownershipFacet),
      },
      {
        facetAddress: await stakingFacet.getAddress(),
        action: 0,
        functionSelectors: selectors(stakingFacet),
      },
      {
        facetAddress: await stakingAdminFacet.getAddress(),
        action: 0,
        functionSelectors: selectors(stakingAdminFacet),
      },
      {
        facetAddress: await stakingViewFacet.getAddress(),
        action: 0,
        functionSelectors: selectors(stakingViewFacet),
      },
      {
        facetAddress: await stakingFactoryFacet.getAddress(),
        action: 0,
        functionSelectors: selectors(stakingFactoryFacet),
      },
    ];

    const diamondCut = await ethers.getContractAt("DiamondCutFacet", await diamond.getAddress());
    const initCalldata = stakingInit.interface.encodeFunctionData("init", [
      await stakingToken.getAddress(),
      await rewardToken.getAddress(),
      REWARD_RATE,
      LOCK_PERIOD,
      PENALTY_RATE,
    ]);

    await (await diamondCut.diamondCut(cut, await stakingInit.getAddress(), initCalldata)).wait();

    const staking = await ethers.getContractAt("StakingFacet", await diamond.getAddress());
    const stakingAdmin = await ethers.getContractAt("StakingAdminFacet", await diamond.getAddress());
    const stakingView = await ethers.getContractAt("StakingViewFacet", await diamond.getAddress());
    const stakingFactory = await ethers.getContractAt("StakingFactoryFacet", await diamond.getAddress());

    await (await rewardToken.transfer(await diamond.getAddress(), 100_000n * 10n ** 18n)).wait();
    await (await stakingToken.transfer(user1.address, 1_000n * 10n ** 18n)).wait();
    await (await stakingToken.transfer(user2.address, 1_000n * 10n ** 18n)).wait();

    return {
      owner,
      user1,
      user2,
      diamond,
      diamondCut,
      stakingToken,
      rewardToken,
      staking,
      stakingAdmin,
      stakingView,
      stakingFactory,
    };
  }

  it("stakes and tracks user info", async function () {
    const { user1, stakingToken, staking, stakingView, diamond } = await deployDiamondFixture();
    const amount = 100n * 10n ** 18n;

    await (await stakingToken.connect(user1).approve(await diamond.getAddress(), amount)).wait();
    await (await staking.connect(user1).stake(amount)).wait();

    const info = await stakingView.getUserInfo(user1.address);
    expect(info[0]).to.equal(amount);
  });

  it("accrues and pays rewards", async function () {
    const { user1, stakingToken, rewardToken, staking, stakingView, diamond } = await deployDiamondFixture();
    const amount = 100n * 10n ** 18n;

    await (await stakingToken.connect(user1).approve(await diamond.getAddress(), amount)).wait();
    await (await staking.connect(user1).stake(amount)).wait();

    await increaseTime(100n);

    const earned = await stakingView.earned(user1.address);
    expect(earned).to.be.gt(0n);

    const before = await rewardToken.balanceOf(user1.address);
    await (await staking.connect(user1).claimRewards()).wait();
    const after = await rewardToken.balanceOf(user1.address);

    expect(after).to.be.gt(before);
  });

  it("restricts admin setters to owner", async function () {
    const { user1, stakingAdmin } = await deployDiamondFixture();
    await expect(stakingAdmin.connect(user1).setPenaltyRate(2000n)).to.be.revertedWith("LibDiamond: must be owner");
  });

  it("applies early-withdraw penalty", async function () {
    const { user1, stakingToken, staking, stakingView, diamond } = await deployDiamondFixture();
    const amount = 100n * 10n ** 18n;

    await (await stakingToken.connect(user1).approve(await diamond.getAddress(), amount)).wait();
    await (await staking.connect(user1).stake(amount)).wait();

    const before = await stakingToken.balanceOf(user1.address);
    await (await staking.connect(user1).withdraw(amount)).wait();
    const after = await stakingToken.balanceOf(user1.address);

    const expectedPenalty = (amount * PENALTY_RATE) / 10_000n;
    expect(after - before).to.equal(amount - expectedPenalty);

    const info = await stakingView.getUserInfo(user1.address);
    expect(info[0]).to.equal(0n);
  });

  it("can add a new facet after deployment (upgrade)", async function () {
    const { diamond, diamondCut } = await deployDiamondFixture();

    const V2 = await ethers.getContractFactory("StakingViewFacetV2");
    const v2Facet = await V2.deploy();

    const v2Cut = [
      {
        facetAddress: await v2Facet.getAddress(),
        action: 0,
        functionSelectors: selectors(v2Facet),
      },
    ];

    await (await diamondCut.diamondCut(v2Cut, ethers.ZeroAddress, "0x")).wait();

    const v2 = await ethers.getContractAt("StakingViewFacetV2", await diamond.getAddress());
    expect(await v2.version()).to.equal("staking-view-v2");
  });

  describe("Factory facet", function () {
    it("creates and tracks pools", async function () {
      const { stakingFactory, stakingToken, rewardToken } = await deployDiamondFixture();

      await (
        await stakingFactory.createPool(
          await stakingToken.getAddress(),
          await rewardToken.getAddress(),
          REWARD_RATE,
          LOCK_PERIOD,
          PENALTY_RATE
        )
      ).wait();

      expect(await stakingFactory.poolCount()).to.equal(1n);
      const pool = await stakingFactory.getPool(0n);
      expect(pool.active).to.equal(true);
      expect(pool.stakingToken).to.equal(await stakingToken.getAddress());
    });

    it("enforces owner-only factory actions", async function () {
      const { stakingFactory, stakingToken, rewardToken, user1 } = await deployDiamondFixture();

      await expect(
        stakingFactory
          .connect(user1)
          .createPool(
            await stakingToken.getAddress(),
            await rewardToken.getAddress(),
            REWARD_RATE,
            LOCK_PERIOD,
            PENALTY_RATE
          )
      ).to.be.revertedWith("LibDiamond: must be owner");
    });

    it("deactivates and activates pools", async function () {
      const { stakingFactory, stakingToken, rewardToken } = await deployDiamondFixture();

      await (
        await stakingFactory.createPool(
          await stakingToken.getAddress(),
          await rewardToken.getAddress(),
          REWARD_RATE,
          LOCK_PERIOD,
          PENALTY_RATE
        )
      ).wait();

      await (await stakingFactory.deactivatePool(0n)).wait();
      expect((await stakingFactory.getPool(0n)).active).to.equal(false);

      await (await stakingFactory.activatePool(0n)).wait();
      expect((await stakingFactory.getPool(0n)).active).to.equal(true);
    });

    it("updates pool parameters on managed pool", async function () {
      const { stakingFactory, stakingToken, rewardToken } = await deployDiamondFixture();

      await (
        await stakingFactory.createPool(
          await stakingToken.getAddress(),
          await rewardToken.getAddress(),
          REWARD_RATE,
          LOCK_PERIOD,
          PENALTY_RATE
        )
      ).wait();

      const poolInfoBefore = await stakingFactory.getPool(0n);
      const managedPool = await ethers.getContractAt("StakingPool", poolInfoBefore.poolAddress);

      const newRewardRate = REWARD_RATE * 2n;
      const newLockPeriod = LOCK_PERIOD * 2n;
      const newPenaltyRate = 1500n;

      await (await stakingFactory.updatePoolParams(0n, newRewardRate, newLockPeriod, newPenaltyRate)).wait();

      expect(await managedPool.rewardRate()).to.equal(newRewardRate);
      expect(await managedPool.lockPeriod()).to.equal(newLockPeriod);
      expect(await managedPool.penaltyRate()).to.equal(newPenaltyRate);

      const poolInfoAfter = await stakingFactory.getPool(0n);
      expect(poolInfoAfter.rewardRate).to.equal(newRewardRate);
      expect(poolInfoAfter.lockPeriod).to.equal(newLockPeriod);
      expect(poolInfoAfter.penaltyRate).to.equal(newPenaltyRate);
    });

    it("funds created pool with reward token", async function () {
      const { stakingFactory, stakingToken, rewardToken, diamond } = await deployDiamondFixture();

      await (
        await stakingFactory.createPool(
          await stakingToken.getAddress(),
          await rewardToken.getAddress(),
          REWARD_RATE,
          LOCK_PERIOD,
          PENALTY_RATE
        )
      ).wait();

      const poolInfo = await stakingFactory.getPool(0n);
      const amount = 500n * 10n ** 18n;

      await (await rewardToken.approve(await diamond.getAddress(), amount)).wait();
      await (await stakingFactory.fundPool(0n, amount)).wait();

      expect(await rewardToken.balanceOf(poolInfo.poolAddress)).to.equal(amount);
    });
  });
});
