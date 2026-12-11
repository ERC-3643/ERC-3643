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

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title IdentityRegistryFuzzTest
/// @notice Checks that, whatever the wallet, identity and country, the registry reads back what was last written to
///  its storage, and that a deleted wallet leaves nothing behind.
/// @dev Each test takes random inputs from Forge and runs 2,000 times; `bound` maps a random input into the range the
///  property needs. Starts from the suite of {TREXSuiteTest}. `tokenAgent` is agent of the registry; Alice and Bob are
///  registered. The registry stores identity addresses without calling them, so any non-zero address works.
contract IdentityRegistryFuzzTest is TREXSuiteTest {

    function testFuzz_registerIdentity_StoresTheIdentityAndTheCountry(
        address _wallet,
        address _identity,
        uint16 _country
    ) public {
        _assumeNewWallet(_wallet);
        vm.assume(_identity != address(0));

        vm.prank(tokenAgent);
        identityRegistry.registerIdentity(_wallet, IIdentity(_identity), _country);

        assertTrue(identityRegistry.contains(_wallet), "registered");
        assertEq(address(identityRegistry.identity(_wallet)), _identity, "identity");
        assertEq(identityRegistry.investorCountry(_wallet), _country, "country");
        assertEq(address(identityRegistryStorage.storedIdentity(_wallet)), _identity, "identity in the storage");
        assertEq(identityRegistryStorage.storedInvestorCountry(_wallet), _country, "country in the storage");
    }

    function testFuzz_registerIdentity_RevertWhen_TheWalletIsAlreadyRegistered(address _identity, uint16 _country)
        public
    {
        vm.assume(_identity != address(0));

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address stored already"));
        identityRegistry.registerIdentity(aliceWallet, IIdentity(_identity), _country);
    }

    function testFuzz_updateCountry_ChangesOnlyTheCountry(uint16 _country) public {
        vm.prank(tokenAgent);
        identityRegistry.updateCountry(aliceWallet, _country);

        assertEq(identityRegistry.investorCountry(aliceWallet), _country, "country");
        assertEq(address(identityRegistry.identity(aliceWallet)), address(aliceIdentity), "identity unchanged");
    }

    function testFuzz_updateIdentity_ChangesOnlyTheIdentity(address _identity) public {
        vm.assume(_identity != address(0));

        vm.prank(tokenAgent);
        identityRegistry.updateIdentity(aliceWallet, IIdentity(_identity));

        assertEq(address(identityRegistry.identity(aliceWallet)), _identity, "identity");
        assertEq(identityRegistry.investorCountry(aliceWallet), ALICE_COUNTRY, "country unchanged");
    }

    function testFuzz_deleteIdentity_LeavesNothingBehind(address _wallet, address _identity, uint16 _country) public {
        _assumeNewWallet(_wallet);
        vm.assume(_identity != address(0));
        vm.startPrank(tokenAgent);
        identityRegistry.registerIdentity(_wallet, IIdentity(_identity), _country);

        identityRegistry.deleteIdentity(_wallet);
        vm.stopPrank();

        assertFalse(identityRegistry.contains(_wallet), "unregistered");
        assertFalse(identityRegistry.isVerified(_wallet), "not verified");
        assertEq(address(identityRegistry.identity(_wallet)), address(0), "no identity");
        assertEq(identityRegistry.investorCountry(_wallet), 0, "no country");
    }

    /// @dev A wallet that was never registered is never verified, whatever claims exist elsewhere.
    function testFuzz_isVerified_ReturnsFalse_ForAnUnregisteredWallet(address _wallet) public view {
        vm.assume(_wallet != aliceWallet && _wallet != bobWallet);

        assertFalse(identityRegistry.isVerified(_wallet), "not verified");
    }

    // ----- Helpers -----

    /// @dev Discards the zero address, which the storage refuses, and the wallets already registered.
    function _assumeNewWallet(address _wallet) private view {
        vm.assume(_wallet != address(0) && !identityRegistry.contains(_wallet));
    }

}
