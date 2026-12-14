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

import { ITREXImplementationAuthority } from "contracts/proxy/authority/ITREXImplementationAuthority.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TREXImplementationAuthorityFuzzTest
/// @notice Checks that a version number is a key on the reference authority: once added, a version cannot be
///  overwritten; only an added version can be used; and the implementation getters always answer for the version in
///  use.
/// @dev Each test takes random inputs from Forge and runs 2,000 times. Starts from the suite of {TREXSuiteTest}: the
///  reference authority, owned by `deployer`, serves version 4.0.0. The authority stores implementation addresses
///  without calling them, so any non-zero address works.
contract TREXImplementationAuthorityFuzzTest is TREXSuiteTest {

    function testFuzz_addAndUseTREXVersion_ServesTheImplementationsOfTheVersionInUse(
        uint8 _major,
        uint8 _minor,
        uint8 _patch,
        address[6] memory _addresses
    ) public {
        vm.assume(!_isSuiteVersion(_major, _minor, _patch));
        _assumeNoZeroAddress(_addresses);
        ITREXImplementationAuthority.TREXContracts memory contracts = _toContracts(_addresses);

        vm.prank(deployer);
        trexImplementationAuthority.addAndUseTREXVersion(_version(_major, _minor, _patch), contracts);

        _assertCurrentVersion(_major, _minor, _patch);
        _assertServes(contracts);

        // Going back to 4.0.0 serves the suite's implementations again.
        vm.prank(deployer);
        trexImplementationAuthority.useTREXVersion(_suiteVersion());
        _assertCurrentVersion(4, 0, 0);
        _assertServes(_implementations());
    }

    function testFuzz_addTREXVersion_RevertWhen_TheVersionExists(
        uint8 _major,
        uint8 _minor,
        uint8 _patch,
        address[6] memory _addresses
    ) public {
        vm.assume(!_isSuiteVersion(_major, _minor, _patch));
        _assumeNoZeroAddress(_addresses);
        ITREXImplementationAuthority.TREXContracts memory contracts = _toContracts(_addresses);
        vm.startPrank(deployer);
        trexImplementationAuthority.addTREXVersion(_version(_major, _minor, _patch), contracts);

        vm.expectRevert(bytes("version already exists"));
        trexImplementationAuthority.addTREXVersion(_version(_major, _minor, _patch), _implementations());
        vm.stopPrank();
    }

    function testFuzz_addTREXVersion_RevertWhen_AnImplementationIsMissing(
        uint8 _patch,
        address[6] memory _addresses,
        uint256 _missing
    ) public {
        vm.assume(_patch != 0);
        uint256 missing = bound(_missing, 0, 5);
        _assumeNoZeroAddress(_addresses);
        _addresses[missing] = address(0);

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trexImplementationAuthority.addTREXVersion(_version(4, 0, _patch), _toContracts(_addresses));
    }

    function testFuzz_useTREXVersion_RevertWhen_TheVersionWasNeverAdded(uint8 _major, uint8 _minor, uint8 _patch)
        public
    {
        vm.assume(!_isSuiteVersion(_major, _minor, _patch));

        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - non existing version"));
        trexImplementationAuthority.useTREXVersion(_version(_major, _minor, _patch));
    }

    // ----- Helpers -----

    /// @dev Discards the address sets with a zero address: a version needs all six implementations.
    function _assumeNoZeroAddress(address[6] memory _addresses) private pure {
        for (uint256 i = 0; i < _addresses.length; ++i) {
            vm.assume(_addresses[i] != address(0));
        }
    }

    /// @dev Whether the version number is 4.0.0, the version the suite already published.
    function _isSuiteVersion(uint8 _major, uint8 _minor, uint8 _patch) private pure returns (bool) {
        return _major == 4 && _minor == 0 && _patch == 0;
    }

    /// @dev The six addresses as the token, CTR, IR, IRS, TIR and MC implementations, in that order.
    function _toContracts(address[6] memory _addresses)
        private
        pure
        returns (ITREXImplementationAuthority.TREXContracts memory)
    {
        return ITREXImplementationAuthority.TREXContracts({
            tokenImplementation: _addresses[0],
            ctrImplementation: _addresses[1],
            irImplementation: _addresses[2],
            irsImplementation: _addresses[3],
            tirImplementation: _addresses[4],
            mcImplementation: _addresses[5]
        });
    }

    /// @dev Asserts that the version in use is `_major`.`_minor`.`_patch`.
    function _assertCurrentVersion(uint8 _major, uint8 _minor, uint8 _patch) private view {
        ITREXImplementationAuthority.Version memory current = trexImplementationAuthority.getCurrentVersion();
        assertEq(current.major, _major, "major");
        assertEq(current.minor, _minor, "minor");
        assertEq(current.patch, _patch, "patch");
    }

    /// @dev Asserts that each implementation getter returns the matching address of `_contracts`.
    function _assertServes(ITREXImplementationAuthority.TREXContracts memory _contracts) private view {
        assertEq(trexImplementationAuthority.getTokenImplementation(), _contracts.tokenImplementation, "token");
        assertEq(trexImplementationAuthority.getCTRImplementation(), _contracts.ctrImplementation, "CTR");
        assertEq(trexImplementationAuthority.getIRImplementation(), _contracts.irImplementation, "IR");
        assertEq(trexImplementationAuthority.getIRSImplementation(), _contracts.irsImplementation, "IRS");
        assertEq(trexImplementationAuthority.getTIRImplementation(), _contracts.tirImplementation, "TIR");
        assertEq(trexImplementationAuthority.getMCImplementation(), _contracts.mcImplementation, "MC");
    }

}
