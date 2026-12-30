#include <Eigen/Core>
#include <emscripten/emscripten.h>

// The caller owns the vector in shared linear memory, including in SIDE_MODULE mode.
extern "C" EMSCRIPTEN_KEEPALIVE void scale_vector(int* values, int factor) {
    Eigen::Map<Eigen::Vector2i> vector(values);
    vector *= factor;
}
