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

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title ModularComplianceHooksTest
/// @notice Tests the three hooks a token calls on its compliance after it moves tokens: `transferred`, `created` and
///  `destroyed`. Each checks its arguments and passes the operation on to every module.
/// @dev Starts from the suite of {TREXSuiteTest}. `setUp` deploys a compliance with two TestModules and binds it to
///  `tokenStandIn`, a plain address that plays the token: only the bound token may call the hooks, and `vm.prank`
///  can then call them as that address.
contract ModularComplianceHooksTest is TREXSuiteTest {

    /// @dev The amount every hook reports. Any non-zero amount works.
    uint256 internal constant AMOUNT = 10;

    /// @dev The address bound as the token of `compliance`.
    address internal tokenStandIn = makeAddr("tokenStandIn");

    /// @dev Owned by `deployer`, bound to `tokenStandIn`, with `moduleA` and `moduleB`.
    ModularCompliance internal compliance;
    TestModule internal moduleA;
    TestModule internal moduleB;

    function setUp() public override {
        super.setUp();
        compliance = _deployModularCompliance();
        moduleA = _deployTestModule();
        moduleB = _deployTestModule();

        vm.startPrank(deployer);
        compliance.addModule(address(moduleA));
        compliance.addModule(address(moduleB));
        compliance.bindToken(tokenStandIn);
        vm.stopPrank();
    }

    // ----- transferred -----

    function test_transferred_PassesTheTransferToEveryModule() public {
        bytes memory moduleCall = abi.encodeCall(TestModule.moduleTransferAction, (aliceWallet, bobWallet, AMOUNT));
        vm.expectCall(address(moduleA), moduleCall);
        vm.expectCall(address(moduleB), moduleCall);

        vm.prank(tokenStandIn);
        compliance.transferred(aliceWallet, bobWallet, AMOUNT);
    }

    function test_transferred_RevertWhen_SenderIsNotTheBoundToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("error : this address is not a token bound to the compliance contract"));
        compliance.transferred(aliceWallet, bobWallet, AMOUNT);
    }

    function test_transferred_RevertWhen_FromIsTheZeroAddress() public {
        vm.prank(tokenStandIn);
        vm.expectRevert(bytes("invalid argument - zero address"));
        compliance.transferred(address(0), bobWallet, AMOUNT);
    }

    function test_transferred_RevertWhen_ToIsTheZeroAddress() public {
        vm.prank(tokenStandIn);
        vm.expectRevert(bytes("invalid argument - zero address"));
        compliance.transferred(aliceWallet, address(0), AMOUNT);
    }

    function test_transferred_RevertWhen_AmountIsZero() public {
        vm.prank(tokenStandIn);
        vm.expectRevert(bytes("invalid argument - no value transfer"));
        compliance.transferred(aliceWallet, bobWallet, 0);
    }

    // ----- created -----

    function test_created_PassesTheMintToEveryModule() public {
        bytes memory moduleCall = abi.encodeCall(TestModule.moduleMintAction, (bobWallet, AMOUNT));
        vm.expectCall(address(moduleA), moduleCall);
        vm.expectCall(address(moduleB), moduleCall);

        vm.prank(tokenStandIn);
        compliance.created(bobWallet, AMOUNT);
    }

    function test_created_RevertWhen_SenderIsNotTheBoundToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("error : this address is not a token bound to the compliance contract"));
        compliance.created(bobWallet, AMOUNT);
    }

    function test_created_RevertWhen_ToIsTheZeroAddress() public {
        vm.prank(tokenStandIn);
        vm.expectRevert(bytes("invalid argument - zero address"));
        compliance.created(address(0), AMOUNT);
    }

    function test_created_RevertWhen_AmountIsZero() public {
        vm.prank(tokenStandIn);
        vm.expectRevert(bytes("invalid argument - no value mint"));
        compliance.created(bobWallet, 0);
    }

    // ----- destroyed -----

    function test_destroyed_PassesTheBurnToEveryModule() public {
        bytes memory moduleCall = abi.encodeCall(TestModule.moduleBurnAction, (aliceWallet, AMOUNT));
        vm.expectCall(address(moduleA), moduleCall);
        vm.expectCall(address(moduleB), moduleCall);

        vm.prank(tokenStandIn);
        compliance.destroyed(aliceWallet, AMOUNT);
    }

    function test_destroyed_RevertWhen_SenderIsNotTheBoundToken() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("error : this address is not a token bound to the compliance contract"));
        compliance.destroyed(aliceWallet, AMOUNT);
    }

    function test_destroyed_RevertWhen_FromIsTheZeroAddress() public {
        vm.prank(tokenStandIn);
        vm.expectRevert(bytes("invalid argument - zero address"));
        compliance.destroyed(address(0), AMOUNT);
    }

    function test_destroyed_RevertWhen_AmountIsZero() public {
        vm.prank(tokenStandIn);
        vm.expectRevert(bytes("invalid argument - no value burn"));
        compliance.destroyed(aliceWallet, 0);
    }

}
