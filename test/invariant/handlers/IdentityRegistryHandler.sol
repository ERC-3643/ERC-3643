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

import { Test } from "@forge-std/Test.sol";
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";

/// @title IdentityRegistryHandler
/// @notice Registers, updates and deletes wallets through two identity registries that share one storage, picking the
///         registry, the wallet and the identity from fixed pools. Keeps a ghost copy of what the storage should hold.
contract IdentityRegistryHandler is Test {

    address public immutable agent;

    IdentityRegistry[] internal registries;
    address[] internal wallets;
    IIdentity[] internal identities;

    /// @dev Wallet => the identity the shared storage should hold for it (zero when unregistered).
    mapping(address => IIdentity) public ghostIdentity;
    /// @dev Wallet => the country the shared storage should hold for it (zero when unregistered).
    mapping(address => uint16) public ghostCountry;

    uint256 public callsRegister;
    uint256 public callsUpdateIdentity;
    uint256 public callsUpdateCountry;
    uint256 public callsDelete;
    uint256 public successfulWrites;

    constructor(
        address _agent,
        IdentityRegistry[] memory _registries,
        address[] memory _wallets,
        IIdentity[] memory _identities
    ) {
        agent = _agent;
        registries = _registries;
        wallets = _wallets;
        identities = _identities;
        for (uint256 i = 0; i < _wallets.length; ++i) {
            ghostIdentity[_wallets[i]] = _registries[0].identity(_wallets[i]);
            ghostCountry[_wallets[i]] = _registries[0].investorCountry(_wallets[i]);
        }
    }

    function registerIdentity(uint256 _registrySeed, uint256 _walletSeed, uint256 _identitySeed, uint16 _country)
        external
    {
        ++callsRegister;
        address wallet = _wallet(_walletSeed);
        IIdentity identity = identities[_identitySeed % identities.length];

        vm.prank(agent);
        try _registry(_registrySeed).registerIdentity(wallet, identity, _country) {
            ++successfulWrites;
            ghostIdentity[wallet] = identity;
            ghostCountry[wallet] = _country;
        } catch { }
    }

    function updateIdentity(uint256 _registrySeed, uint256 _walletSeed, uint256 _identitySeed) external {
        ++callsUpdateIdentity;
        address wallet = _wallet(_walletSeed);
        IIdentity identity = identities[_identitySeed % identities.length];

        vm.prank(agent);
        try _registry(_registrySeed).updateIdentity(wallet, identity) {
            ++successfulWrites;
            ghostIdentity[wallet] = identity;
        } catch { }
    }

    function updateCountry(uint256 _registrySeed, uint256 _walletSeed, uint16 _country) external {
        ++callsUpdateCountry;
        address wallet = _wallet(_walletSeed);

        vm.prank(agent);
        try _registry(_registrySeed).updateCountry(wallet, _country) {
            ++successfulWrites;
            ghostCountry[wallet] = _country;
        } catch { }
    }

    function deleteIdentity(uint256 _registrySeed, uint256 _walletSeed) external {
        ++callsDelete;
        address wallet = _wallet(_walletSeed);

        vm.prank(agent);
        try _registry(_registrySeed).deleteIdentity(wallet) {
            ++successfulWrites;
            delete ghostIdentity[wallet];
            delete ghostCountry[wallet];
        } catch { }
    }

    // ----- Views used by the invariant contract -----

    function walletCount() external view returns (uint256) {
        return wallets.length;
    }

    function walletAt(uint256 _index) external view returns (address) {
        return wallets[_index];
    }

    function registryCount() external view returns (uint256) {
        return registries.length;
    }

    function registryAt(uint256 _index) external view returns (IdentityRegistry) {
        return registries[_index];
    }

    // ----- Internals -----

    function _registry(uint256 _seed) private view returns (IdentityRegistry) {
        return registries[_seed % registries.length];
    }

    function _wallet(uint256 _seed) private view returns (address) {
        return wallets[_seed % wallets.length];
    }

}
