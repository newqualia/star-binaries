#include <Eigen/Core>
#include <Eigen/LU>

bool star_eigen_smoke() {
    Eigen::Matrix2d matrix;
    matrix << 3.0, 1.0,
              1.0, 2.0;
    const Eigen::Vector2d expected(2.0, 3.0);
    const Eigen::Vector2d rhs = matrix * expected;
    const Eigen::Vector2d solution = matrix.fullPivLu().solve(rhs);
    return rhs.isApprox(Eigen::Vector2d(9.0, 8.0)) &&
        solution.isApprox(expected) && (matrix * solution).isApprox(rhs);
}
