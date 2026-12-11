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

contract IdentityRegistryStorageTest is TREXSuiteTest {

    /// @dev Mirrors IIdentityRegistryStorage: solc 0.8.17 cannot emit an event through its interface name.
    event IdentityRegistryUnbound(address indexed identityRegistry);
    event IdentityModified(IIdentity indexed oldIdentity, IIdentity indexed newIdentity);
    event CountryModified(address indexed investorAddress, uint16 indexed country);

    // ----- init -----

    function test_init_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        identityRegistryStorage.init();
    }

    // ----- addIdentityToStorage -----

    function test_addIdentityToStorage_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistryStorage.addIdentityToStorage(charlieWallet, charlieIdentity, 42);
    }

    function test_addIdentityToStorage_RevertWhen_IdentityIsTheZeroAddress() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.addIdentityToStorage(charlieWallet, IIdentity(address(0)), 42);
    }

    function test_addIdentityToStorage_RevertWhen_WalletIsTheZeroAddress() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.addIdentityToStorage(address(0), charlieIdentity, 42);
    }

    function test_addIdentityToStorage_RevertWhen_WalletIsAlreadyStored() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address stored already"));
        identityRegistryStorage.addIdentityToStorage(bobWallet, charlieIdentity, 42);
    }

    // ----- modifyStoredIdentity -----

    function test_modifyStoredIdentity_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistryStorage.modifyStoredIdentity(charlieWallet, charlieIdentity);
    }

    function test_modifyStoredIdentity_RevertWhen_IdentityIsTheZeroAddress() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.modifyStoredIdentity(charlieWallet, IIdentity(address(0)));
    }

    function test_modifyStoredIdentity_RevertWhen_WalletIsTheZeroAddress() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.modifyStoredIdentity(address(0), charlieIdentity);
    }

    function test_modifyStoredIdentity_RevertWhen_WalletIsNotStored() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address not stored yet"));
        identityRegistryStorage.modifyStoredIdentity(charlieWallet, charlieIdentity);
    }

    function test_modifyStoredIdentity_ReplacesTheStoredIdentity() public {
        _makeTokenAgentStorageAgent();

        vm.expectEmit(address(identityRegistryStorage));
        emit IdentityModified(aliceIdentity, charlieIdentity);
        vm.prank(tokenAgent);
        identityRegistryStorage.modifyStoredIdentity(aliceWallet, charlieIdentity);

        assertEq(address(identityRegistryStorage.storedIdentity(aliceWallet)), address(charlieIdentity), "identity");
    }

    // ----- modifyStoredInvestorCountry -----

    function test_modifyStoredInvestorCountry_ReplacesTheStoredCountry() public {
        _makeTokenAgentStorageAgent();

        vm.expectEmit(address(identityRegistryStorage));
        emit CountryModified(aliceWallet, 250);
        vm.prank(tokenAgent);
        identityRegistryStorage.modifyStoredInvestorCountry(aliceWallet, 250);

        assertEq(identityRegistryStorage.storedInvestorCountry(aliceWallet), 250, "country");
    }

    function test_modifyStoredInvestorCountry_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistryStorage.modifyStoredInvestorCountry(charlieWallet, 42);
    }

    function test_modifyStoredInvestorCountry_RevertWhen_WalletIsTheZeroAddress() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.modifyStoredInvestorCountry(address(0), 42);
    }

    function test_modifyStoredInvestorCountry_RevertWhen_WalletIsNotStored() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address not stored yet"));
        identityRegistryStorage.modifyStoredInvestorCountry(charlieWallet, 42);
    }

    // ----- removeIdentityFromStorage -----

    function test_removeIdentityFromStorage_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistryStorage.removeIdentityFromStorage(charlieWallet);
    }

    function test_removeIdentityFromStorage_RevertWhen_WalletIsTheZeroAddress() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.removeIdentityFromStorage(address(0));
    }

    function test_removeIdentityFromStorage_RevertWhen_WalletIsNotStored() public {
        _makeTokenAgentStorageAgent();

        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address not stored yet"));
        identityRegistryStorage.removeIdentityFromStorage(charlieWallet);
    }

    // ----- bindIdentityRegistry -----

    function test_bindIdentityRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistryStorage.bindIdentityRegistry(address(charlieIdentity));
    }

    function test_bindIdentityRegistry_RevertWhen_IdentityRegistryIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.bindIdentityRegistry(address(0));
    }

    /// @dev The suite's identity registry is already bound, so 299 more registries reach the limit of 300.
    function test_bindIdentityRegistry_RevertWhen_ThreeHundredRegistriesAreAlreadyBound() public {
        vm.startPrank(deployer);
        for (uint256 i = 0; i < 299; ++i) {
            identityRegistryStorage.bindIdentityRegistry(makeAddr(string.concat("identityRegistry", vm.toString(i))));
        }

        vm.expectRevert(bytes("cannot bind more than 300 IR to 1 IRS"));
        identityRegistryStorage.bindIdentityRegistry(address(charlieIdentity));
        vm.stopPrank();
    }

    // ----- unbindIdentityRegistry -----

    function test_unbindIdentityRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistryStorage.unbindIdentityRegistry(address(charlieIdentity));
    }

    function test_unbindIdentityRegistry_RevertWhen_IdentityRegistryIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.unbindIdentityRegistry(address(0));
    }

    function test_unbindIdentityRegistry_RevertWhen_IdentityRegistryIsNotBound() public {
        vm.startPrank(deployer);
        identityRegistryStorage.unbindIdentityRegistry(address(identityRegistry));

        vm.expectRevert(bytes("identity registry is not stored"));
        identityRegistryStorage.unbindIdentityRegistry(address(identityRegistry));
        vm.stopPrank();
    }

    function test_unbindIdentityRegistry_UnbindsTheIdentityRegistry() public {
        vm.startPrank(deployer);
        identityRegistryStorage.bindIdentityRegistry(address(charlieIdentity));
        identityRegistryStorage.bindIdentityRegistry(address(bobIdentity));

        vm.expectEmit(address(identityRegistryStorage));
        emit IdentityRegistryUnbound(address(charlieIdentity));
        identityRegistryStorage.unbindIdentityRegistry(address(charlieIdentity));
        vm.stopPrank();

        address[] memory linkedRegistries = identityRegistryStorage.linkedIdentityRegistries();
        assertEq(linkedRegistries.length, 2, "two registries should remain bound");
        assertEq(linkedRegistries[0], address(identityRegistry), "first registry");
        assertEq(linkedRegistries[1], address(bobIdentity), "the last registry should take the unbound slot");
    }

    // ----- Helpers -----

    function _makeTokenAgentStorageAgent() private {
        vm.prank(deployer);
        identityRegistryStorage.addAgent(tokenAgent);
    }

}
