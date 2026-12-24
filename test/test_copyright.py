# SPDX-FileCopyrightText: 2026 Kota Matsunaga
# SPDX-License-Identifier: BSD-3-Clause

from ament_copyright.main import main
import pytest


@pytest.mark.copyright
@pytest.mark.linter
def test_copyright():
    rc = main(argv=['.', 'test'])
    assert rc == 0, 'Found errors'
