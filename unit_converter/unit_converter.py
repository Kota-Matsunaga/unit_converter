# SPDX-FileCopyrightText: 2026 Kota Matsunaga
# SPDX-License-Identifier: BSD-3-Clause

import math

import rclpy
from rclpy.node import Node
from std_msgs.msg import Float64


class UnitConverter(Node):
    """Convert incoming degree values to radians."""

    def __init__(self):
        super().__init__('unit_converter')
        self.pub = self.create_publisher(Float64, 'output_value', 10)
        self.sub = self.create_subscription(
            Float64,
            'input_value',
            self.cb,
            10,
        )

    def cb(self, msg):
        out_msg = Float64()
        out_msg.data = math.radians(msg.data)
        self.pub.publish(out_msg)
        self.get_logger().info(f'deg: {msg.data} -> rad: {out_msg.data}')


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
