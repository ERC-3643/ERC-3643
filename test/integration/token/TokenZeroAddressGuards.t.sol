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

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { PermissiveIdentityRegistry } from "test/integration/mocks/PermissiveIdentityRegistry.sol";

/// @title TokenZeroAddressGuardsTest
/// @notice Tests the ERC-20 checks inside the token that refuse the zero address as a sender, recipient, owner or
///  spender.
/// @dev Starts from the suite of {TREXSuiteTest}. These checks run after the token's own rules, so each test has to
///  get past those rules first:
///  - the identity registry never verifies the zero address, so the transfer and mint tests swap it for
///    PermissiveIdentityRegistry, which verifies every address;
///  - the zero address holds no token, so the forced transfer and burn tests use an amount of 0, which passes the
///    balance checks.
contract TokenZeroAddressGuardsTest is TREXSuiteTest {

    // ----- transfer -----

    function test_transfer_RevertWhen_TheRecipientIsTheZeroAddress() public {
        _usePermissiveIdentityRegistry();

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("ERC20: transfer to the zero address"));
        token.transfer(address(0), 1);
    }

    // ----- forcedTransfer -----

    function test_forcedTransfer_RevertWhen_TheSourceIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("ERC20: transfer from the zero address"));
        token.forcedTransfer(address(0), bobWallet, 0);
    }

    // ----- mint -----

    function test_mint_RevertWhen_TheRecipientIsTheZeroAddress() public {
        _usePermissiveIdentityRegistry();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("ERC20: mint to the zero address"));
        token.mint(address(0), 1);
    }

    // ----- burn -----

    function test_burn_RevertWhen_TheHolderIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("ERC20: burn from the zero address"));
        token.burn(address(0), 0);
    }

    // ----- approve -----

    function test_approve_RevertWhen_TheSpenderIsTheZeroAddress() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("ERC20: approve to the zero address"));
        token.approve(address(0), 1);
    }

    /// @dev No transaction comes from the zero address on a real network; `vm.prank` makes it the sender here.
    function test_approve_RevertWhen_TheOwnerIsTheZeroAddress() public {
        vm.prank(address(0));
        vm.expectRevert(bytes("ERC20: approve from the zero address"));
        token.approve(bobWallet, 1);
    }

    // ----- Helpers -----

    /// @dev Replaces the token's identity registry with one that verifies every address.
    function _usePermissiveIdentityRegistry() private {
        PermissiveIdentityRegistry permissiveRegistry = new PermissiveIdentityRegistry();
        vm.prank(deployer);
        token.setIdentityRegistry(address(permissiveRegistry));
    }

}
