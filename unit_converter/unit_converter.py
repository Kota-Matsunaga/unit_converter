# SPDX-FileCopyrightText: 2026 Kota Matsunaga
# SPDX-License-Identifier: BSD-3-Clause

import math

import rclpy
from rclpy.node import Node
from std_msgs.msg import Float64


CONVERTERS = {
    'deg_to_rad': math.radians,
    'rad_to_deg': math.degrees,
    'kmh_to_ms': lambda v: v / 3.6,
    'ms_to_kmh': lambda v: v * 3.6,
}


class UnitConverter(Node):
    """Convert incoming float values based on the selected mode."""

    def __init__(self):
        super().__init__('unit_converter')
        self.declare_parameter('mode', 'deg_to_rad')
        initial_mode = self.get_parameter('mode').value
        if initial_mode not in CONVERTERS:
            self.get_logger().error(
                f'Unknown mode: {initial_mode}. '
                f'Choose from {list(CONVERTERS.keys())}.'
            )
        else:
            self.get_logger().info(f'Started with mode: {initial_mode}')

        self.pub = self.create_publisher(Float64, 'output_value', 10)
        self.sub = self.create_subscription(
            Float64,
            'input_value',
            self.cb,
            10,
        )

    def convert(self, value, mode):
        if not math.isfinite(value):
            self.get_logger().warning(f'Ignored non-finite value: {value}')
            return None

        converter = CONVERTERS.get(mode)
        if converter is None:
            self.get_logger().error(
                f'Unknown mode: {mode}. '
                f'Choose from {list(CONVERTERS.keys())}.'
            )
            return None

        return converter(value)

    def cb(self, msg):
        mode = self.get_parameter('mode').value
        result = self.convert(msg.data, mode)
        if result is None:
            return

        out_msg = Float64()
        out_msg.data = result
        self.pub.publish(out_msg)
        self.get_logger().info(f'[{mode}] {msg.data} -> {out_msg.data}')


def main():
    rclpy.init()
    node = UnitConverter()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.destroy_node()
        if rclpy.ok():
            rclpy.shutdown()
