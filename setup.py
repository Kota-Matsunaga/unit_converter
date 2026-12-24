# SPDX-FileCopyrightText: 2026 Kota Matsunaga
# SPDX-License-Identifier: BSD-3-Clause

from setuptools import find_packages, setup

package_name = 'unit_converter'

setup(
    name=package_name,
    version='0.0.0',
    packages=find_packages(exclude=['test']),
    data_files=[
        ('share/ament_index/resource_index/packages',
            ['resource/' + package_name]),
        ('share/' + package_name, ['package.xml']),
    ],
    install_requires=['setuptools'],
    zip_safe=True,
    maintainer='Kota Matsunaga',
    maintainer_email='s25c1102vh@chibatech.ac.jp',
    description='ROS 2 node that converts Float64 values between deg/rad and km/h/m/s units',
    license='BSD-3-Clause',
    extras_require={
        'test': [
            'pytest',
        ],
    },
    entry_points={
        'console_scripts': [
            'unit_converter = unit_converter.unit_converter:main',
        ],
    },
)
