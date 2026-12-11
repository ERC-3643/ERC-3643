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

/// @dev The ERC-20 zero-address guards inside the token. The identity registry never verifies the zero address, so
///  transfers and mints to it are refused before these guards; the tests that need to get past the registry run
///  with PermissiveIdentityRegistry in its place.
contract TokenZeroAddressGuardsTest is TREXSuiteTest {

    function test_transfer_RevertWhen_TheRecipientIsTheZeroAddress() public {
        _usePermissiveIdentityRegistry();

        vm.prank(aliceWallet);
        vm.expectRevert(bytes("ERC20: transfer to the zero address"));
        token.transfer(address(0), 1);
    }

    function test_forcedTransfer_RevertWhen_TheSourceIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("ERC20: transfer from the zero address"));
        token.forcedTransfer(address(0), bobWallet, 0);
    }

    function test_mint_RevertWhen_TheRecipientIsTheZeroAddress() public {
        _usePermissiveIdentityRegistry();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("ERC20: mint to the zero address"));
        token.mint(address(0), 1);
    }

    function test_burn_RevertWhen_TheHolderIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("ERC20: burn from the zero address"));
        token.burn(address(0), 0);
    }

    function test_approve_RevertWhen_TheSpenderIsTheZeroAddress() public {
        vm.prank(aliceWallet);
        vm.expectRevert(bytes("ERC20: approve to the zero address"));
        token.approve(address(0), 1);
    }

    function test_approve_RevertWhen_TheOwnerIsTheZeroAddress() public {
        vm.prank(address(0));
        vm.expectRevert(bytes("ERC20: approve from the zero address"));
        token.approve(bobWallet, 1);
    }

    function _usePermissiveIdentityRegistry() private {
        PermissiveIdentityRegistry permissiveRegistry = new PermissiveIdentityRegistry();
        vm.prank(deployer);
        token.setIdentityRegistry(address(permissiveRegistry));
    }

}
