// SPDX-License-Identifier: GPL-3.0
//
//                                             :+#####%%%%%%%%%%%%%%+
//                                         .-*@@@%+.:+%@@@@@%%#***%@@%=
//                                     :=*%@@@#=.      :#@@%       *@@@%=
//                       .-+*%@%*-.:+%@@@@@@+.     -*+:  .=#.       :%@@@%-
//                   :=*@@@@%%@@@@@@@@@%@@@-   .=#@@@%@%=             =@@@@#.
//             -=+#%@@%#*=:.  :%@@@@%.   -*@@#*@@@@@@@#=:-              *@@@@+
//            =@@%=:.     :=:   *@@@@@%#-   =%*%@@@@#+-.        =+       :%@@@%-
//           -@@%.     .+@@@     =+=-.         @@#-           +@@@%-       =@@@@%:
//          :@@@.    .+@@#%:                   :    .=*=-::.-%@@@+*@@=       +@@@@#.
//          %@@:    +@%%*                         =%@@@@@@@@@@@#.  .*@%-       +@@@@*.
//         #@@=                                .+@@@@%:=*@@@@@-      :%@%:      .*@@@@+
//        *@@*                                +@@@#-@@%-:%@@*          +@@#.      :%@@@@-
//       -@@%           .:-=++*##%%%@@@@@@@@@@@@*. :@+.@@@%:            .#@@+       =@@@@#:
//      .@@@*-+*#%%%@@@@@@@@@@@@@@@@%%#**@@%@@@.   *@=*@@#                :#@%=      .#@@@@#-
//      -%@@@@@@@@@@@@@@@*+==-:-@@@=    *@# .#@*-=*@@@@%=                 -%@@@*       =@@@@@%-
//         -+%@@@#.   %@%%=   -@@:+@: -@@*    *@@*-::                   -%@@%=.         .*@@@@@#
//            *@@@*  +@* *@@##@@-  #@*@@+    -@@=          .         :+@@@#:           .-+@@@%+-
//             +@@@%*@@:..=@@@@*   .@@@*   .#@#.       .=+-       .=%@@@*.         :+#@@@@*=:
//              =@@@@%@@@@@@@@@@@@@@@@@@@@@@%-      :+#*.       :*@@@%=.       .=#@@@@%+:
//               .%@@=                 .....    .=#@@+.       .#@@@*:       -*%@@@@%+.
//                 +@@#+===---:::...         .=%@@*-         +@@@+.      -*@@@@@%+.
//                  -@@@@@@@@@@@@@@@@@@@@@@%@@@@=          -@@@+      -#@@@@@#=.
//                    ..:::---===+++***###%%%@@@#-       .#@@+     -*@@@@@#=.
//                                           @@@@@@+.   +@@*.   .+@@@@@%=.
//                                          -@@@@@=   =@@%:   -#@@@@%+.
//                                          +@@@@@. =@@@=  .+@@@@@*:
//                                          #@@@@#:%@@#. :*@@@@#-
//                                          @@@@@%@@@= :#@@@@+.
//                                         :@@@@@@@#.:#@@@%-
//                                         +@@@@@@-.*@@@*:
//                                         #@@@@#.=@@@+.
//                                         @@@@+-%@%=
//                                        :@@@#%@%=
//                                        +@@@@%-
//                                        :#%%=
//

pragma solidity 0.8.17;

import { TestERC20 } from "contracts/_testContracts/TestERC20.sol";
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { ITREXGateway } from "contracts/factory/ITREXGateway.sol";
import {
    BatchMaxLengthExceeded,
    DeployerAlreadyExists,
    DeployerDoesNotExist,
    DeploymentFeesAlreadyDisabled,
    DeploymentFeesAlreadyEnabled,
    DiscountOutOfRange,
    OnlyAdminCall,
    PublicCannotDeployOnBehalf,
    PublicDeploymentAlreadyDisabled,
    PublicDeploymentAlreadyEnabled,
    PublicDeploymentsNotAllowed,
    TREXGateway,
    ZeroAddress
} from "contracts/factory/TREXGateway.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

contract TREXGatewayTest is TREXSuiteTest {

    /// @dev Mirror ITREXGateway, ITREXFactory, IERC20 and Ownable: solc 0.8.17 cannot emit an event through its
    ///  contract name.
    event FactorySet(address indexed factory);
    event PublicDeploymentStatusSet(bool indexed publicDeploymentStatus);
    event DeploymentFeeSet(uint256 indexed fee, address indexed feeToken, address indexed feeCollector);
    event DeploymentFeeEnabled(bool indexed isEnabled);
    event DeployerAdded(address indexed deployer);
    event DeployerRemoved(address indexed deployer);
    event FeeDiscountApplied(address indexed deployer, uint16 discount);
    event GatewaySuiteDeploymentProcessed(address indexed requester, address intendedOwner, uint256 feeApplied);
    event TREXSuiteDeployed(
        address indexed _token, address _ir, address _irs, address _tir, address _ctr, address _mc, string indexed _salt
    );
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event Transfer(address indexed from, address indexed to, uint256 value);

    uint256 internal constant DEPLOYMENT_FEE = 20_000;
    uint16 internal constant HALF_DISCOUNT = 5000; // 50%, in basis points
    uint16 internal constant FULL_DISCOUNT = 10_000; // 100%, in basis points
    uint16 internal constant OUT_OF_RANGE_DISCOUNT = 12_000; // 120%, in basis points

    // ----- setFactory -----

    function test_setFactory_RevertWhen_SenderIsNotTheOwner() public {
        TREXGateway gateway = _deployGateway(address(0), false);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.setFactory(address(trexFactory));
    }

    function test_setFactory_RevertWhen_FactoryIsTheZeroAddress() public {
        TREXGateway gateway = _deployGateway(address(0), false);

        vm.prank(deployer);
        vm.expectRevert(ZeroAddress.selector);
        gateway.setFactory(address(0));
    }

    function test_setFactory_SetsTheFactory() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        assertEq(gateway.getFactory(), address(0), "no factory at deployment");

        vm.expectEmit(address(gateway));
        emit FactorySet(address(trexFactory));
        vm.prank(deployer);
        gateway.setFactory(address(trexFactory));

        assertEq(gateway.getFactory(), address(trexFactory), "factory");
    }

    // ----- setPublicDeploymentStatus -----

    function test_setPublicDeploymentStatus_RevertWhen_SenderIsNotTheOwner() public {
        TREXGateway gateway = _deployGateway(address(0), false);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.setPublicDeploymentStatus(true);
    }

    function test_setPublicDeploymentStatus_RevertWhen_StatusDoesNotChange() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);

        vm.expectRevert(PublicDeploymentAlreadyDisabled.selector);
        gateway.setPublicDeploymentStatus(false);

        gateway.setPublicDeploymentStatus(true);
        vm.expectRevert(PublicDeploymentAlreadyEnabled.selector);
        gateway.setPublicDeploymentStatus(true);
        vm.stopPrank();
    }

    function test_setPublicDeploymentStatus_SetsTheNewStatus() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        assertFalse(gateway.getPublicDeploymentStatus(), "public deployments disabled at deployment");

        vm.expectEmit(address(gateway));
        emit PublicDeploymentStatusSet(true);
        vm.prank(deployer);
        gateway.setPublicDeploymentStatus(true);

        assertTrue(gateway.getPublicDeploymentStatus(), "public deployments enabled");
    }

    // ----- transferFactoryOwnership -----

    function test_transferFactoryOwnership_RevertWhen_SenderIsNotTheOwner() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.transferFactoryOwnership(anotherWallet);
    }

    function test_transferFactoryOwnership_TransfersTheFactoryOwnership() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.expectEmit(address(trexFactory));
        emit OwnershipTransferred(address(gateway), deployer);
        vm.prank(deployer);
        gateway.transferFactoryOwnership(deployer);
    }

    // ----- enableDeploymentFee -----

    function test_enableDeploymentFee_RevertWhen_SenderIsNotTheOwner() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.enableDeploymentFee(true);
    }

    function test_enableDeploymentFee_RevertWhen_StatusDoesNotChange() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);

        vm.expectRevert(DeploymentFeesAlreadyDisabled.selector);
        gateway.enableDeploymentFee(false);

        gateway.enableDeploymentFee(true);
        vm.expectRevert(DeploymentFeesAlreadyEnabled.selector);
        gateway.enableDeploymentFee(true);
        vm.stopPrank();
    }

    function test_enableDeploymentFee_SetsTheNewStatus() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        assertFalse(gateway.isDeploymentFeeEnabled(), "fees disabled at deployment");

        vm.expectEmit(address(gateway));
        emit DeploymentFeeEnabled(true);
        vm.prank(deployer);
        gateway.enableDeploymentFee(true);

        assertTrue(gateway.isDeploymentFeeEnabled(), "fees enabled");
    }

    // ----- setDeploymentFee -----

    function test_setDeploymentFee_RevertWhen_SenderIsNotTheOwner() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.setDeploymentFee(100, address(token), anotherWallet);
    }

    function test_setDeploymentFee_RevertWhen_FeeTokenOrCollectorIsTheZeroAddress() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);

        vm.expectRevert(ZeroAddress.selector);
        gateway.setDeploymentFee(100, address(0), deployer);

        vm.expectRevert(ZeroAddress.selector);
        gateway.setDeploymentFee(100, address(token), address(0));
        vm.stopPrank();
    }

    function test_setDeploymentFee_SetsTheFeeStructure() public {
        TREXGateway gateway = _deployGateway(address(0), false);

        vm.expectEmit(address(gateway));
        emit DeploymentFeeSet(100, address(token), deployer);
        vm.prank(deployer);
        gateway.setDeploymentFee(100, address(token), deployer);

        ITREXGateway.Fee memory feeStructure = gateway.getDeploymentFee();
        assertEq(feeStructure.fee, 100, "fee");
        assertEq(feeStructure.feeToken, address(token), "fee token");
        assertEq(feeStructure.feeCollector, deployer, "fee collector");
    }

    // ----- addDeployer -----

    function test_addDeployer_RevertWhen_SenderIsNotAnAdmin() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.addDeployer(anotherWallet);
    }

    function test_addDeployer_RevertWhen_OwnerAddsAnExistingDeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);
        gateway.addDeployer(tokenAgent);

        vm.expectRevert(abi.encodeWithSelector(DeployerAlreadyExists.selector, tokenAgent));
        gateway.addDeployer(tokenAgent);
        vm.stopPrank();
    }

    function test_addDeployer_OwnerAddsADeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        assertFalse(gateway.isDeployer(tokenAgent), "not a deployer yet");

        vm.expectEmit(address(gateway));
        emit DeployerAdded(tokenAgent);
        vm.prank(deployer);
        gateway.addDeployer(tokenAgent);

        assertTrue(gateway.isDeployer(tokenAgent), "deployer added");
    }

    function test_addDeployer_RevertWhen_AgentAddsAnExistingDeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);
        gateway.addAgent(tokenAgent);
        gateway.addDeployer(tokenAgent);
        vm.stopPrank();

        vm.prank(tokenAgent);
        vm.expectRevert(abi.encodeWithSelector(DeployerAlreadyExists.selector, tokenAgent));
        gateway.addDeployer(tokenAgent);
    }

    function test_addDeployer_AgentAddsADeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        assertFalse(gateway.isDeployer(tokenAgent), "not a deployer yet");
        vm.prank(deployer);
        gateway.addAgent(tokenAgent);

        vm.expectEmit(address(gateway));
        emit DeployerAdded(tokenAgent);
        vm.prank(tokenAgent);
        gateway.addDeployer(tokenAgent);

        assertTrue(gateway.isDeployer(tokenAgent), "deployer added");
    }

    // ----- batchAddDeployer -----

    function test_batchAddDeployer_RevertWhen_SenderIsNotAnAdmin() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.batchAddDeployer(_addressArray(anotherWallet));
    }

    function test_batchAddDeployer_RevertWhen_OwnerBatchIncludesAnExistingDeployer(uint256 _position) public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);
        gateway.addDeployer(tokenAgent);
        address[] memory newDeployers = _withAddressAt(_newAddresses(9), tokenAgent, bound(_position, 0, 9));

        vm.expectRevert(abi.encodeWithSelector(DeployerAlreadyExists.selector, tokenAgent));
        gateway.batchAddDeployer(newDeployers);
        vm.stopPrank();
    }

    function test_batchAddDeployer_RevertWhen_MoreThanFiveHundredDeployers() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory newDeployers = _repeatedAddress(makeAddr("duplicate"), 501);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, 500));
        gateway.batchAddDeployer(newDeployers);
    }

    function test_batchAddDeployer_OwnerAddsOneDeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        assertFalse(gateway.isDeployer(tokenAgent), "not a deployer yet");

        vm.expectEmit(address(gateway));
        emit DeployerAdded(tokenAgent);
        vm.prank(deployer);
        gateway.batchAddDeployer(_addressArray(tokenAgent));

        assertTrue(gateway.isDeployer(tokenAgent), "deployer added");
    }

    function test_batchAddDeployer_OwnerAddsTenDeployers() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory newDeployers = _newAddresses(10);
        _assertNoneIsDeployer(gateway, newDeployers);

        _expectDeployersAdded(gateway, newDeployers);
        vm.prank(deployer);
        gateway.batchAddDeployer(newDeployers);

        _assertAllAreDeployers(gateway, newDeployers);
    }

    function test_batchAddDeployer_RevertWhen_AgentBatchIncludesAnExistingDeployer(uint256 _position) public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.prank(deployer);
        gateway.addAgent(anotherWallet);
        vm.startPrank(anotherWallet);
        gateway.addDeployer(tokenAgent);
        address[] memory newDeployers = _withAddressAt(_newAddresses(9), tokenAgent, bound(_position, 0, 9));

        vm.expectRevert(abi.encodeWithSelector(DeployerAlreadyExists.selector, tokenAgent));
        gateway.batchAddDeployer(newDeployers);
        vm.stopPrank();
    }

    function test_batchAddDeployer_AgentAddsOneDeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.prank(deployer);
        gateway.addAgent(anotherWallet);
        assertFalse(gateway.isDeployer(tokenAgent), "not a deployer yet");

        vm.expectEmit(address(gateway));
        emit DeployerAdded(tokenAgent);
        vm.prank(anotherWallet);
        gateway.batchAddDeployer(_addressArray(tokenAgent));

        assertTrue(gateway.isDeployer(tokenAgent), "deployer added");
    }

    function test_batchAddDeployer_AgentAddsTenDeployers() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory newDeployers = _newAddresses(10);
        _assertNoneIsDeployer(gateway, newDeployers);
        vm.prank(deployer);
        gateway.addAgent(anotherWallet);

        _expectDeployersAdded(gateway, newDeployers);
        vm.prank(anotherWallet);
        gateway.batchAddDeployer(newDeployers);

        _assertAllAreDeployers(gateway, newDeployers);
    }

    // ----- removeDeployer -----

    function test_removeDeployer_RevertWhen_SenderIsNotAnAdmin() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.removeDeployer(anotherWallet);
    }

    function test_removeDeployer_RevertWhen_DeployerDoesNotExist() public {
        TREXGateway gateway = _deployGateway(address(0), false);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(DeployerDoesNotExist.selector, tokenAgent));
        gateway.removeDeployer(tokenAgent);
    }

    function test_removeDeployer_RemovesTheDeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);
        gateway.addDeployer(tokenAgent);
        assertTrue(gateway.isDeployer(tokenAgent), "deployer before removal");

        vm.expectEmit(address(gateway));
        emit DeployerRemoved(tokenAgent);
        gateway.removeDeployer(tokenAgent);
        vm.stopPrank();

        assertFalse(gateway.isDeployer(tokenAgent), "deployer removed");
    }

    // ----- batchRemoveDeployer -----

    function test_batchRemoveDeployer_RevertWhen_SenderIsNotAnAdmin() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.batchRemoveDeployer(_addressArray(anotherWallet));
    }

    function test_batchRemoveDeployer_RevertWhen_DeployerDoesNotExist() public {
        TREXGateway gateway = _deployGateway(address(0), false);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(DeployerDoesNotExist.selector, tokenAgent));
        gateway.batchRemoveDeployer(_addressArray(tokenAgent));
    }

    function test_batchRemoveDeployer_OwnerRemovesTheDeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);
        gateway.addDeployer(tokenAgent);
        assertTrue(gateway.isDeployer(tokenAgent), "deployer before removal");

        vm.expectEmit(address(gateway));
        emit DeployerRemoved(tokenAgent);
        gateway.batchRemoveDeployer(_addressArray(tokenAgent));
        vm.stopPrank();

        assertFalse(gateway.isDeployer(tokenAgent), "deployer removed");
    }

    function test_batchRemoveDeployer_RevertWhen_AgentBatchIncludesANonDeployer() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory deployers = _newAddresses(9);
        vm.startPrank(deployer);
        gateway.batchAddDeployer(deployers);
        gateway.addAgent(tokenAgent);
        vm.stopPrank();
        address[] memory deployersAndStranger = _withAddressAt(deployers, tokenAgent, 9);

        vm.prank(tokenAgent);
        vm.expectRevert(abi.encodeWithSelector(DeployerDoesNotExist.selector, tokenAgent));
        gateway.batchRemoveDeployer(deployersAndStranger);
    }

    function test_batchRemoveDeployer_RevertWhen_MoreThanFiveHundredDeployers() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory deployers = _repeatedAddress(makeAddr("duplicate"), 501);
        vm.prank(deployer);
        gateway.addAgent(tokenAgent);

        vm.prank(tokenAgent);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, 500));
        gateway.batchRemoveDeployer(deployers);
    }

    function test_batchRemoveDeployer_AgentRemovesTheDeployers() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory deployers = _newAddresses(10);
        vm.startPrank(deployer);
        gateway.batchAddDeployer(deployers);
        gateway.addAgent(tokenAgent);
        vm.stopPrank();

        for (uint256 i = 0; i < deployers.length; ++i) {
            vm.expectEmit(address(gateway));
            emit DeployerRemoved(deployers[i]);
        }
        vm.prank(tokenAgent);
        gateway.batchRemoveDeployer(deployers);

        _assertNoneIsDeployer(gateway, deployers);
    }

    // ----- applyFeeDiscount -----

    function test_applyFeeDiscount_RevertWhen_SenderIsNotAnAdmin() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.applyFeeDiscount(anotherWallet, HALF_DISCOUNT);
    }

    function test_applyFeeDiscount_RevertWhen_DiscountIsOutOfRange() public {
        TREXGateway gateway = _deployGateway(address(0), false);

        vm.prank(deployer);
        vm.expectRevert(DiscountOutOfRange.selector);
        gateway.applyFeeDiscount(anotherWallet, OUT_OF_RANGE_DISCOUNT);
    }

    function test_applyFeeDiscount_AppliesTheDiscount() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), deployer);
        assertEq(gateway.calculateFee(bobWallet), DEPLOYMENT_FEE, "full fee before the discount");

        vm.expectEmit(address(gateway));
        emit FeeDiscountApplied(bobWallet, HALF_DISCOUNT);
        gateway.applyFeeDiscount(bobWallet, HALF_DISCOUNT);
        vm.stopPrank();

        assertEq(gateway.calculateFee(bobWallet), DEPLOYMENT_FEE / 2, "half fee after the discount");
    }

    // ----- batchApplyFeeDiscount -----

    function test_batchApplyFeeDiscount_RevertWhen_SenderIsNotAnAdmin() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);

        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.batchApplyFeeDiscount(_addressArray(anotherWallet), _discounts(HALF_DISCOUNT, 1));
    }

    function test_batchApplyFeeDiscount_RevertWhen_DiscountIsOutOfRange() public {
        TREXGateway gateway = _deployGateway(address(0), false);

        vm.prank(deployer);
        vm.expectRevert(DiscountOutOfRange.selector);
        gateway.batchApplyFeeDiscount(_addressArray(anotherWallet), _discounts(OUT_OF_RANGE_DISCOUNT, 1));
    }

    function test_batchApplyFeeDiscount_RevertWhen_MoreThanFiveHundredEntries() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory deployers = _repeatedAddress(makeAddr("duplicate"), 501);
        uint16[] memory discounts = _discounts(HALF_DISCOUNT, 501);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, 500));
        gateway.batchApplyFeeDiscount(deployers, discounts);
    }

    function test_batchApplyFeeDiscount_OwnerAppliesTheDiscount() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        vm.startPrank(deployer);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), deployer);
        assertEq(gateway.calculateFee(bobWallet), DEPLOYMENT_FEE, "full fee before the discount");

        vm.expectEmit(address(gateway));
        emit FeeDiscountApplied(bobWallet, HALF_DISCOUNT);
        gateway.batchApplyFeeDiscount(_addressArray(bobWallet), _discounts(HALF_DISCOUNT, 1));
        vm.stopPrank();

        assertEq(gateway.calculateFee(bobWallet), DEPLOYMENT_FEE / 2, "half fee after the discount");
    }

    function test_batchApplyFeeDiscount_RevertWhen_AgentBatchIncludesADiscountOutOfRange(uint16 _validDiscount) public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory deployers = _newAddresses(10);
        uint16[] memory discounts = _discounts(uint16(bound(_validDiscount, 0, FULL_DISCOUNT - 1)), 10);
        discounts[9] = OUT_OF_RANGE_DISCOUNT;
        vm.prank(deployer);
        gateway.addAgent(tokenAgent);

        vm.prank(tokenAgent);
        vm.expectRevert(DiscountOutOfRange.selector);
        gateway.batchApplyFeeDiscount(deployers, discounts);
    }

    function test_batchApplyFeeDiscount_AgentAppliesTheDiscounts() public {
        TREXGateway gateway = _deployGateway(address(0), false);
        address[] memory deployers = _newAddresses(10);
        uint16[] memory discounts = _discounts(HALF_DISCOUNT, 10);
        vm.startPrank(deployer);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), deployer);
        gateway.addAgent(tokenAgent);
        vm.stopPrank();

        for (uint256 i = 0; i < deployers.length; ++i) {
            vm.expectEmit(address(gateway));
            emit FeeDiscountApplied(deployers[i], discounts[i]);
        }
        vm.prank(tokenAgent);
        gateway.batchApplyFeeDiscount(deployers, discounts);

        for (uint256 i = 0; i < deployers.length; ++i) {
            assertEq(gateway.calculateFee(deployers[i]), DEPLOYMENT_FEE / 2, "half fee after the discount");
        }
    }

    // ----- deployTREXSuite -----

    function test_deployTREXSuite_RevertWhen_PublicDeploymentsAreDisabledAndSenderIsNotADeployer() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(anotherWallet);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(anotherWallet);
        vm.expectRevert(PublicDeploymentsNotAllowed.selector);
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_PublicSenderDeploysOnBehalfOfSomeoneElse() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(bobWallet);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(anotherWallet);
        vm.expectRevert(PublicCannotDeployOnBehalf.selector);
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_PublicSenderDeploysForFree_WhenFeesAreDisabled() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);

        _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, 0);
        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_defaultTokenDetails(anotherWallet), _noClaims());
    }

    function test_deployTREXSuite_PublicSenderPaysTheFullFee_WithoutDiscount() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);
        TestERC20 feeToken = _enableDeploymentFee(gateway, 100_000, DEPLOYMENT_FEE, 0);

        _expectFeePaid(feeToken, DEPLOYMENT_FEE);
        _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, DEPLOYMENT_FEE);
        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_defaultTokenDetails(anotherWallet), _noClaims());

        assertEq(feeToken.balanceOf(anotherWallet), 80_000, "balance after the fee");
    }

    function test_deployTREXSuite_PublicSenderPaysHalfTheFee_WithAFiftyPercentDiscount() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);
        TestERC20 feeToken = _enableDeploymentFee(gateway, 100_000, DEPLOYMENT_FEE, HALF_DISCOUNT);

        _expectFeePaid(feeToken, DEPLOYMENT_FEE / 2);
        _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, DEPLOYMENT_FEE / 2);
        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_defaultTokenDetails(anotherWallet), _noClaims());

        assertEq(feeToken.balanceOf(anotherWallet), 90_000, "balance after the fee");
    }

    function test_deployTREXSuite_DeployerDeploys_WhenPublicDeploymentsAreDisabled() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        vm.prank(deployer);
        gateway.addDeployer(anotherWallet);

        _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, 0);
        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_defaultTokenDetails(anotherWallet), _noClaims());
    }

    function test_deployTREXSuite_DeployerDeploysOnBehalfOfSomeoneElse() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        vm.prank(deployer);
        gateway.addDeployer(anotherWallet);

        _expectSuiteDeployedThroughGateway(gateway, anotherWallet, bobWallet, 0);
        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_defaultTokenDetails(bobWallet), _noClaims());
    }

    function test_deployTREXSuite_DeployerPaysTheFullFee_WithoutDiscount() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        vm.prank(deployer);
        gateway.addDeployer(anotherWallet);
        TestERC20 feeToken = _enableDeploymentFee(gateway, 100_000, DEPLOYMENT_FEE, 0);

        _expectFeePaid(feeToken, DEPLOYMENT_FEE);
        _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, DEPLOYMENT_FEE);
        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_defaultTokenDetails(anotherWallet), _noClaims());

        assertEq(feeToken.balanceOf(anotherWallet), 80_000, "balance after the fee");
    }

    function test_deployTREXSuite_DeployerPaysHalfTheFee_WithAFiftyPercentDiscount() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        vm.prank(deployer);
        gateway.addDeployer(anotherWallet);
        TestERC20 feeToken = _enableDeploymentFee(gateway, 100_000, DEPLOYMENT_FEE, HALF_DISCOUNT);

        _expectFeePaid(feeToken, DEPLOYMENT_FEE / 2);
        _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, DEPLOYMENT_FEE / 2);
        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_defaultTokenDetails(anotherWallet), _noClaims());

        assertEq(feeToken.balanceOf(anotherWallet), 90_000, "balance after the fee");
    }

    /// @dev A full discount skips the fee transfer altogether: no Transfer event, a fee of 0 in the gateway event.
    function test_deployTREXSuite_DeployerPaysNoFee_WithAFullDiscount() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        vm.prank(deployer);
        gateway.addDeployer(anotherWallet);
        TestERC20 feeToken = _enableDeploymentFee(gateway, 100_000, DEPLOYMENT_FEE, FULL_DISCOUNT);

        _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, 0);
        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_defaultTokenDetails(anotherWallet), _noClaims());

        assertEq(feeToken.balanceOf(anotherWallet), 100_000, "balance untouched");
    }

    // ----- batchDeployTREXSuite -----

    function test_batchDeployTREXSuite_RevertWhen_PublicDeploymentsAreDisabledAndSenderIsNotADeployer() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(anotherWallet, 5);

        vm.prank(anotherWallet);
        vm.expectRevert(PublicDeploymentsNotAllowed.selector);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_RevertWhen_PublicSenderDeploysOneSuiteOnBehalfOfSomeoneElse() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(anotherWallet, 5);
        tokenDetails[4] = _tokenDetails(bobWallet, "Token name behalf", "SYM42");

        vm.prank(anotherWallet);
        vm.expectRevert(PublicCannotDeployOnBehalf.selector);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_RevertWhen_MoreThanFiveSuites() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(anotherWallet, 6);

        vm.prank(anotherWallet);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, 5));
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_PublicSenderDeploysForFree_WhenFeesAreDisabled() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(anotherWallet, 5);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, 0);
        }
        vm.prank(anotherWallet);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_PublicSenderPaysTheFullFeeForEachSuite_WithoutDiscount() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);
        TestERC20 feeToken = _enableDeploymentFee(gateway, 500_000, 5 * DEPLOYMENT_FEE, 0);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(anotherWallet, 5);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectFeePaid(feeToken, DEPLOYMENT_FEE);
            _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, DEPLOYMENT_FEE);
        }
        vm.prank(anotherWallet);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);

        assertEq(feeToken.balanceOf(anotherWallet), 400_000, "balance after five fees");
    }

    function test_batchDeployTREXSuite_PublicSenderPaysHalfTheFeeForEachSuite_WithAFiftyPercentDiscount() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), true);
        TestERC20 feeToken = _enableDeploymentFee(gateway, 500_000, 5 * DEPLOYMENT_FEE / 2, HALF_DISCOUNT);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(anotherWallet, 5);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectFeePaid(feeToken, DEPLOYMENT_FEE / 2);
            _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, DEPLOYMENT_FEE / 2);
        }
        vm.prank(anotherWallet);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);

        assertEq(feeToken.balanceOf(anotherWallet), 450_000, "balance after five half fees");
    }

    function test_batchDeployTREXSuite_DeployerDeploys_WhenPublicDeploymentsAreDisabled() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        vm.prank(deployer);
        gateway.addDeployer(anotherWallet);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(anotherWallet, 5);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectSuiteDeployedThroughGateway(gateway, anotherWallet, anotherWallet, 0);
        }
        vm.prank(anotherWallet);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_DeployerDeploysOnBehalfOfSomeoneElse() public {
        TREXGateway gateway = _deployGateway(address(trexFactory), false);
        vm.prank(deployer);
        gateway.addDeployer(anotherWallet);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(bobWallet, 5);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectSuiteDeployedThroughGateway(gateway, anotherWallet, bobWallet, 0);
        }
        vm.prank(anotherWallet);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    // ----- Helpers -----

    /// @dev Deploys a gateway owned by `deployer` and hands it the ownership of the suite's TREXFactory.
    function _deployGateway(address _factory, bool _publicDeploymentStatus) private returns (TREXGateway gateway) {
        vm.startPrank(deployer);
        gateway = new TREXGateway(_factory, _publicDeploymentStatus);
        trexFactory.transferOwnership(address(gateway));
        vm.stopPrank();
    }

    /// @dev Turns fees on at DEPLOYMENT_FEE, collected by `deployer` in a new TestERC20. `anotherWallet` gets
    ///  `_minted` fee tokens, approves the gateway for `_approved` of them, and gets `_discount` on its fees.
    function _enableDeploymentFee(TREXGateway _gateway, uint256 _minted, uint256 _approved, uint16 _discount)
        private
        returns (TestERC20 feeToken)
    {
        vm.startPrank(deployer);
        feeToken = new TestERC20("FeeToken", "FT");
        feeToken.mint(anotherWallet, _minted);
        _gateway.setDeploymentFee(DEPLOYMENT_FEE, address(feeToken), deployer);
        _gateway.enableDeploymentFee(true);
        if (_discount > 0) {
            _gateway.applyFeeDiscount(anotherWallet, _discount);
        }
        vm.stopPrank();

        vm.prank(anotherWallet);
        feeToken.approve(address(_gateway), _approved);
    }

    /// @dev Expects `anotherWallet` to pay `_fee` fee tokens to `deployer`, the fee collector.
    function _expectFeePaid(TestERC20 _feeToken, uint256 _fee) private {
        vm.expectEmit(address(_feeToken));
        emit Transfer(anotherWallet, deployer, _fee);
    }

    /// @dev Expects the factory to deploy a suite, then the gateway to report it. The suite addresses depend on the
    ///  CREATE2 deployments, so only the emitter and the event of TREXSuiteDeployed are checked.
    function _expectSuiteDeployedThroughGateway(
        TREXGateway _gateway,
        address _requester,
        address _intendedOwner,
        uint256 _feeApplied
    ) private {
        vm.expectEmit(false, false, false, false, address(trexFactory));
        emit TREXSuiteDeployed(address(0), address(0), address(0), address(0), address(0), address(0), "");
        vm.expectEmit(address(_gateway));
        emit GatewaySuiteDeploymentProcessed(_requester, _intendedOwner, _feeApplied);
    }

    function _expectDeployersAdded(TREXGateway _gateway, address[] memory _deployers) private {
        for (uint256 i = 0; i < _deployers.length; ++i) {
            vm.expectEmit(address(_gateway));
            emit DeployerAdded(_deployers[i]);
        }
    }

    function _assertNoneIsDeployer(TREXGateway _gateway, address[] memory _accounts) private view {
        for (uint256 i = 0; i < _accounts.length; ++i) {
            assertFalse(_gateway.isDeployer(_accounts[i]), "should not be a deployer");
        }
    }

    function _assertAllAreDeployers(TREXGateway _gateway, address[] memory _accounts) private view {
        for (uint256 i = 0; i < _accounts.length; ++i) {
            assertTrue(_gateway.isDeployer(_accounts[i]), "should be a deployer");
        }
    }

    function _defaultTokenDetails(address _owner) private pure returns (ITREXFactory.TokenDetails memory) {
        return _tokenDetails(_owner, "Token name", "SYM");
    }

    /// @dev `_count` suites owned by `_owner`, named "Token name 0", "Token name 1"... with symbols "SYM0", "SYM1"...
    function _batch(address _owner, uint256 _count)
        private
        pure
        returns (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails)
    {
        tokenDetails = new ITREXFactory.TokenDetails[](_count);
        claimDetails = new ITREXFactory.ClaimDetails[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            string memory index = vm.toString(i);
            tokenDetails[i] = _tokenDetails(_owner, string.concat("Token name ", index), string.concat("SYM", index));
            claimDetails[i] = _noClaims();
        }
    }

    function _addressArray(address _account) private pure returns (address[] memory accounts) {
        accounts = new address[](1);
        accounts[0] = _account;
    }

    /// @dev `_count` distinct labelled addresses that hold no role on any gateway.
    function _newAddresses(uint256 _count) private returns (address[] memory accounts) {
        accounts = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            accounts[i] = makeAddr(string.concat("newDeployer", vm.toString(i)));
        }
    }

    function _repeatedAddress(address _account, uint256 _count) private pure returns (address[] memory accounts) {
        accounts = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            accounts[i] = _account;
        }
    }

    /// @dev Copy of `_accounts` with `_inserted` inserted at `_position`.
    function _withAddressAt(address[] memory _accounts, address _inserted, uint256 _position)
        private
        pure
        returns (address[] memory accounts)
    {
        accounts = new address[](_accounts.length + 1);
        uint256 source = 0;
        for (uint256 i = 0; i < accounts.length; ++i) {
            accounts[i] = i == _position ? _inserted : _accounts[source++];
        }
    }

    function _discounts(uint16 _discount, uint256 _count) private pure returns (uint16[] memory discounts) {
        discounts = new uint16[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            discounts[i] = _discount;
        }
    }

}
